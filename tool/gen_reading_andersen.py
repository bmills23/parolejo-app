# -*- coding: utf-8 -*-
import os
import json, re

paragraphs_text = [
    "Estis iam imperiestro. Li tre amis novajn vestojn. Li donis sian tutan monon por havi belajn vestojn.",
    "Iun tagon venis al la urbo du fremduloj. Ili diris, ke ili estas teksistoj. Ili promesis teksi mirindan ŝtofon. Tiu ŝtofo, ili diris, estas nevidebla por ĉiu homo, kiu estas malsaĝa.",
    "La imperiestro pensis: per tia ŝtofo mi povos vidi, kiu en mia lando estas malsaĝa. Do li donis al la teksistoj multe da mono kaj oro.",
    "La teksistoj laboris tage kaj nokte, sed iliaj teksiloj estis malplenaj. Ili kudris nenion.",
    "La imperiestro sendis sian maljunan ministron por rigardi. La ministro rigardis, sed li vidis nenion. Ho ve, li pensis, ĉu mi estas malsaĝa? Tion mi ne volis montri. Do li diris: la ŝtofo estas tre bela.",
    "Fine la imperiestro mem marŝis tra la urbo en siaj novaj vestoj. Ĉiuj homoj kriis: kiel belaj vestoj! Neniu volis ŝajni malsaĝa.",
    "Sed eta infano diris laŭte: sed li portas nenion! Kaj fine ĉiuj homoj komprenis la veron.",
]

VOWELS = "oaeiu"
VERB = {"as", "is", "os", "us"}
PUNCT = set(".,:;!?")

KEEP_WHOLE = {'tre','do','da','ke','ho','ve','mem','jam','nun','nur','ankaŭ','eĉ','ja','plej','pli','tro','ĉi','for'}

def morphemes(word):
    if word.lower() in KEEP_WHOLE:
        return [word]
    endings = []
    w = word
    # accusative -n
    if w.endswith("n") and len(w) - 1 >= 2:
        endings.insert(0, "n"); w = w[:-1]
    # plural -j
    if w.endswith("j") and len(w) - 1 >= 2:
        endings.insert(0, "j"); w = w[:-1]
    # verb tense (2 char) or final POS vowel (1 char)
    if w[-2:] in VERB and len(w) - 2 >= 2:
        endings.insert(0, w[-2:]); w = w[:-2]
    elif w[-1] in VOWELS and len(w) - 1 >= 2:
        endings.insert(0, w[-1]); w = w[:-1]
    return [w] + endings

def tokenize(text):
    out = []
    for raw in text.split():
        # peel leading/trailing punctuation
        core = raw
        lead, trail = [], []
        while core and core[0] in PUNCT:
            lead.append(core[0]); core = core[1:]
        while core and core[-1] in PUNCT:
            trail.insert(0, core[-1]); core = core[:-1]
        for p in lead:
            out.append({"type": "punct", "text": p})
        if core:
            out.append({"type": "word", "text": core, "morphemes": morphemes(core)})
        for p in trail:
            out.append({"type": "punct", "text": p})
    return out

title = "La novaj vestoj de la imperiestro"
authoring = {
    "id": "ci-b1-andersen-imperiestro-vestoj",
    "title": title,
    "level": "B1",
    "series": "Andersen-adaptoj",
    "characterThread": "memstara fabelo",
    "source": {
        "originalTitle": "The Emperor's New Clothes",
        "author": "Hans Christian Andersen",
        "translator": None,
        "sourceUrl": "https://en.wikisource.org/wiki/Fairy_Tales_(Andersen)",
        "license": "public-domain",
        "publicDomainBasis": "Hans Christian Andersen mortis en 1875; originala Esperanta rerakonto, sendependa de iu ajn ekzistanta traduko.",
        "adaptationNote": "Originala simpligita Esperanta rerakonto de Bryan Mills de la publika-havaĵa fabelo de Hans Christian Andersen (mortis 1875).",
    },
    "titleTokens": tokenize(title),
    "paragraphs": [tokenize(p) for p in paragraphs_text],
    "audioAssetRef": None,
    "grammarNote": "",
}

path = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "tool/data/reading/imperiestro-vestoj.authoring.json",
)
with open(path, "w", encoding="utf-8") as f:
    json.dump(authoring, f, ensure_ascii=False, indent=2)
nwords = sum(1 for p in authoring["paragraphs"] for t in p if t["type"] == "word")
print("wrote", path)
print("paragraphs:", len(authoring["paragraphs"]), "words:", nwords)
# sample tokenization for review
import itertools
flat = list(itertools.chain.from_iterable(authoring["paragraphs"]))
for t in flat[:14]:
    if t["type"] == "word":
        print(" ", t["text"], "->", "+".join(t["morphemes"]))
