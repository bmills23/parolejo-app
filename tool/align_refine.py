"""Second alignment pass: learn how this narrator sounds each letter, then
re-place every word edge at 5 ms resolution.

Esperanto spelling is phonetic and all 26 minutes are one speaker, so a small
hidden Markov model with three states per letter, started from the wav2vec2
letter positions and re-estimated on these recordings, is enough. A separate
pause model, also learnt here, absorbs room tone and the narrator's breaths.
"""
import numpy as np
import scipy.fft

STEP_MS = 5
STATES = 3
REACH_MS = 220  # how far a letter may move from where wav2vec2 heard it
DRAWL_MS = 600  # how far a word's first and last letter may stretch outward
PAUSE = "_"


def features(x, sr=16000):
    step, win = sr * STEP_MS // 1000, sr * 20 // 1000
    n = len(x) // step
    emph = np.append(x[0], x[1:] - 0.97 * x[:-1])
    frames = np.lib.stride_tricks.sliding_window_view(np.pad(emph, win // 2), win)[::step][:n]
    spec = np.abs(np.fft.rfft(frames * np.hamming(win), 512, axis=1)) ** 2
    mel = lambda f: 2595 * np.log10(1 + f / 700)
    pts = 700 * (10 ** (np.linspace(mel(60), mel(7800), 28) / 2595) - 1) * 512 / sr
    k = np.arange(257)
    bank = np.stack([np.clip(np.minimum((k - a) / (b - a), (c - k) / (c - b)), 0, None)
                     for a, b, c in zip(pts[:-2], pts[1:-1], pts[2:])])
    logmel = np.log(spec @ bank.T + 1e-8)
    cep = scipy.fft.dct(logmel, axis=1, norm="ortho")[:, :13]
    d1 = np.gradient(cep, axis=0) * 2
    d2 = np.gradient(d1, axis=0) * 2
    f = np.hstack([cep, d1, d2])
    return (f - f.mean(0)) / f.std(0)


class Gaussians:
    """One full-covariance Gaussian per letter state, shrunk toward the pooled
    covariance when a letter is rare; several for the pause."""

    def __init__(self):
        self.models = {}

    def fit(self, frames_by_state):
        dim = next(iter(frames_by_state.values())).shape[1]
        centred = [v - v.mean(0) for k, v in frames_by_state.items() if k[0] != PAUSE and len(v)]
        pooled = np.cov(np.vstack(centred).T) + 1e-3 * np.eye(dim)
        for key, v in frames_by_state.items():
            if key[0] == PAUSE:
                self.models[key] = self._mixture(v, pooled)
            else:
                self.models[key] = [(1.0, *self._one(v, pooled))]

    @staticmethod
    def _one(v, pooled, prior=150):
        cov = (np.cov(v.T) * len(v) + prior * pooled) / (len(v) + prior) if len(v) > 2 else pooled
        prec = np.linalg.inv(cov)
        return v.mean(0), np.linalg.cholesky(prec), 0.5 * np.linalg.slogdet(prec)[1]

    def _mixture(self, v, pooled, parts=4):
        order = np.argsort(v[:, 0])
        label = np.empty(len(v), int)
        label[order] = np.arange(len(v)) * parts // len(v)
        for _ in range(15):
            centres = np.stack([v[label == p].mean(0) if (label == p).any() else v.mean(0)
                                for p in range(parts)])
            label = ((v[:, None] - centres) ** 2).sum(2).argmin(1)
        return [((label == p).mean(), *self._one(v[label == p], pooled))
                for p in range(parts) if (label == p).sum() > 20]

    def score(self, key, f):
        out = [np.log(w) + logdet - 0.5 * (((f - mean) @ root) ** 2).sum(1)
               for w, mean, root, logdet in self.models[key]]
        return np.logaddexp.reduce(out, axis=0)


def build_states(words, centres):
    """States in order: pause, word, pause, word, ..., pause. `centres` holds a
    time in steps for each letter of each word."""
    reach, drawl = REACH_MS / STEP_MS, DRAWL_MS / STEP_MS
    keys, lo, hi, word_of = [], [], [], []
    flat = [c for w in centres for c in w]

    def add(key, a, b, word):
        keys.append(key), lo.append(a), hi.append(b), word_of.append(word)

    add((PAUSE, 0), 0, flat[0] + reach, -1)
    at = 0
    for n, (w, cs) in enumerate(zip(words, centres)):
        for m, (c, t) in enumerate(zip(w, cs)):
            # A drawn-out sound may fill all the time up to its neighbours;
            # at the edge of a word, up to a limit, as a pause may follow.
            k = at + m
            before = flat[k - 1] if k else 0
            after = flat[k + 1] if k + 1 < len(flat) else np.inf
            a = min(t - reach, before if m else max(before, t - drawl))
            b = max(t + reach, after if m + 1 < len(cs) else min(after, t + drawl))
            for s in range(STATES):
                add((c, s), a, b, n)
        at += len(cs)
        nxt = flat[at] if at < len(flat) else np.inf
        add((PAUSE, 0), cs[-1] - reach, nxt + reach, -1)
    return keys, np.array(lo), np.array(hi), np.array(word_of)


def viterbi(table, column, lo, hi, optional):
    """Best monotone path. `table[:, column[j]]` scores state j; a state that is
    `optional` (a pause) may be skipped. Returns the state for every step."""
    T, S = len(table), len(column)
    a = np.maximum.accumulate(np.clip(np.ceil(lo), 0, T - 1)).astype(int)
    b = np.minimum.accumulate(np.clip(hi, 0, T - 1)[::-1])[::-1].astype(int)
    b[-1] = T - 1
    first = np.searchsorted(b, np.arange(T), "left")  # first state still open
    last = np.searchsorted(a, np.arange(T), "right") - 1  # last state already open
    prev = np.full(S + 2, -np.inf)  # offset by 2 so j-1 and j-2 always exist
    skip = np.zeros(S, bool)
    skip[2:] = optional[1:-1]
    back = []
    prev[2] = table[0, column[0]]
    if optional[0] and last[0] >= 1:
        prev[3] = table[0, column[1]]
    for t in range(1, T):
        i, j = first[t], last[t] + 1
        stay, step = prev[i + 2:j + 2], prev[i + 1:j + 1]
        jump = np.where(skip[i:j], prev[i:j], -np.inf)
        options = np.stack([stay, step, jump])
        choice = options.argmax(0)
        value = options[choice, np.arange(j - i)] + table[t, column[i:j]]
        prev[first[t - 1] + 2:last[t - 1] + 3] = -np.inf
        prev[i + 2:j + 2] = value
        back.append((i, choice.astype(np.int8)))
    end = S - 1
    if optional[-1] and prev[S] > prev[S + 1]:
        end = S - 2
    if not np.isfinite(prev[end + 2]):
        raise ValueError("no path: letter positions leave a word too little room")
    path = np.empty(T, int)
    path[-1] = end
    for t in range(T - 1, 0, -1):
        i, choice = back[t - 1]
        path[t - 1] = path[t] - choice[path[t] - i]
    return path


def refine(lessons, rounds=6, log=None):
    """`lessons`: [(features, words, letter centres in ms, quiet mask)].
    Returns [(start_ms, end_ms) per word] per lesson."""
    built = [build_states(w, [[c / STEP_MS for c in cs] for cs in centres])
             for _, w, centres, _ in lessons]
    paths = []
    for (f, words, centres, quiet), (keys, *_ ) in zip(lessons, built):
        # Starting guess: split evenly between letter centres; quiet is pause.
        flat = np.array([c for cs in centres for c in cs]) / STEP_MS
        edges = np.concatenate([[flat[0] - 12], (flat[:-1] + flat[1:]) / 2, [flat[-1] + 12]])
        state_of_letter = [j for j, k in enumerate(keys) if k[0] != PAUSE and k[1] == 0]
        path = np.full(len(f), -1)
        for k, j in enumerate(state_of_letter):
            s, e = max(edges[k], flat[k] - 14), min(edges[k + 1], flat[k] + 14)
            cuts = np.linspace(s, e, STATES + 1).round().astype(int).clip(0, len(f))
            for q in range(STATES):
                path[cuts[q]:cuts[q + 1]] = j + q
        path[quiet] = 0
        paths.append(path)
    model = Gaussians()
    for r in range(rounds):
        pools = {}
        for (f, *_), (keys, *_), path in zip(lessons, built, paths):
            names = sorted(set(keys))
            code = np.array([names.index(k) for k in keys])
            used = path >= 0
            labels = code[path[used]]
            for n in np.unique(labels):
                pools.setdefault(names[n], []).append(f[used][labels == n])
        model.fit({k: np.vstack(v) for k, v in pools.items()})
        moved, new_paths = [], []
        for (f, *_), (keys, lo, hi, _), old in zip(lessons, built, paths):
            names = sorted(set(keys))
            table = np.stack([model.score(k, f) for k in names], 1)
            path = viterbi(table, np.array([names.index(k) for k in keys]), lo, hi,
                           np.array([k[0] == PAUSE for k in keys]))
            moved.append((path != old).mean())
            new_paths.append(path)
        paths = new_paths
        if log:
            log(f"round {r + 1}: {100 * np.mean(moved):.1f}% of steps changed")
    out = []
    for (_, words, *_), (_, _, _, word_of), path in zip(lessons, built, paths):
        owner = word_of[path]
        spans = []
        for n in range(len(words)):
            at = np.flatnonzero(owner == n)
            spans.append((int(at[0]) * STEP_MS, int(at[-1] + 1) * STEP_MS))
        out.append(spans)
    return out
