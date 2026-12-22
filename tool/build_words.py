"""Tạo assets/words.json từ tool/data/*.txt + CMUdict (IPA giọng Mỹ).

Chạy:  python tool/build_words.py <đường dẫn cmudict.dict>
words_<topic>.txt : text|pos|level|nghĩa|ví dụ|dịch ví dụ
phrases_*.txt     : text|level|[topic|]nghĩa|ví dụ|dịch ví dụ
"""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
INLINE_MAX = 20
TOPICS = {'daily', 'work', 'travel', 'food', 'health', 'feeling', 'money', 'nature', 'study', 'social'}
FILE_TOPIC = {'home_money': 'money', 'study_tech': 'study'}
V = {'AA': 'ɑː', 'AE': 'æ', 'AH': 'ʌ', 'AO': 'ɔː', 'AW': 'aʊ', 'AY': 'aɪ', 'EH': 'e', 'ER': 'ɝː',
     'EY': 'eɪ', 'IH': 'ɪ', 'IY': 'iː', 'OW': 'oʊ', 'OY': 'ɔɪ', 'UH': 'ʊ', 'UW': 'uː'}
WEAK = {'AH': 'ə', 'ER': 'ɚ', 'IY': 'i'}
C = {'B': 'b', 'CH': 'tʃ', 'D': 'd', 'DH': 'ð', 'F': 'f', 'G': 'ɡ', 'HH': 'h', 'JH': 'dʒ', 'K': 'k',
     'L': 'l', 'M': 'm', 'N': 'n', 'NG': 'ŋ', 'P': 'p', 'R': 'r', 'S': 's', 'SH': 'ʃ', 'T': 't',
     'TH': 'θ', 'V': 'v', 'W': 'w', 'Y': 'j', 'Z': 'z', 'ZH': 'ʒ'}
ONSETS = {'P L','P R','B L','B R','T R','D R','K L','K R','G L','G R','F L','F R','TH R','SH R','S P','S T',
          'S K','S M','S N','S L','S W','T W','D W','K W','G W','P Y','B Y','K Y','M Y','F Y','HH Y','V Y',
          'S P L','S P R','S T R','S K R','S K W','S K Y'}
# Dạng yếu trong cụm từ
WEAKFORM = {'a': 'ə', 'an': 'ən', 'the': 'ðə', 'to': 'tə', 'of': 'əv', 'for': 'fɚ', 'from': 'frəm'}
# (từ, từ loại) có cách đọc khác mục đầu tiên của CMUdict
OVERRIDE = {('resume', 'n'): 'ˈrezəmeɪ', ('wind', 'n'): 'wɪnd', ('refund', 'n'): 'ˈriːfʌnd',
            ('increase', 'v'): 'ɪnˈkriːs', ('contract', 'n'): 'ˈkɑːntrækt', ('update', 'v'): 'ʌpˈdeɪt',
            ('research', 'n'): 'ˈriːsɝːtʃ', ('excuse', 'v'): 'ɪkˈskjuːz', ('separate', 'adj'): 'ˈseprət'}

# CMUdict đánh trọng âm/nguyên âm khác từ điển người học -> sửa tay
FIX = {'sometimes': 'ˈsʌmtaɪmz', 'probably': 'ˈprɑːbəbli', 'perfect': 'ˈpɝːfekt', 'discount': 'ˈdɪskaʊnt',
       'headache': 'ˈhedeɪk', 'leftovers': 'ˈleftˌoʊvɚz', 'network': 'ˈnetwɝːk', 'password': 'ˈpæswɝːd',
       'passport': 'ˈpæspɔːrt', 'restroom': 'ˈrestruːm', 'checkout': 'ˈtʃekaʊt', 'hospital': 'ˈhɑːspɪtəl',
       'vegetarian': 'ˌvedʒəˈteriən', 'raw': 'rɔː', 'cough': 'kɔːf', 'caught': 'kɔːt', 'outside': 'ˌaʊtˈsaɪd',
       'nearby': 'ˌnɪrˈbaɪ', 'immediately': 'ɪˈmiːdiətli', 'borrow': 'ˈbɑːroʊ', 'translate': 'ˈtrænzleɪt',
       'frustrated': 'ˈfrʌstreɪtɪd', 'replace': 'rɪˈpleɪs', 'hurry': 'ˈhɝːri', 'worry': 'ˈwɝːri',
       'worried': 'ˈwɝːrid', 'prefer': 'prɪˈfɝː', 'preferred': 'prɪˈfɝːd', 'courage': 'ˈkɝːrɪdʒ',
       'encourage': 'ɪnˈkɝːrɪdʒ', 'currency': 'ˈkɝːrənsi', 'currently': 'ˈkɝːrəntli', 'practice': 'ˈpræktɪs'}


def load_cmu(path):
    d = {}
    for line in open(path, encoding='utf-8'):
        w, *ph = line.split('#')[0].split()
        if '(' not in w:
            d[w] = ph
    return d


def to_ipa(ph):
    syl, onset = [], []          # mỗi âm tiết: [onset], nguyên âm, stress, [coda]
    for p in ph:
        if p[-1].isdigit():
            if syl:              # tách cụm phụ âm giữa: onset hợp lệ dài nhất
                k = 0
                while len(onset) - k > 1 and ' '.join(onset[k:]) not in ONSETS:
                    k += 1
                if onset[k:] == ['NG']:
                    k += 1
                syl[-1][3] += onset[:k]
                onset = onset[k:]
            syl.append([onset, p[:-1], p[-1], []])
            onset = []
        else:
            onset.append(p)
    syl[-1][3] += onset
    out = ''
    for on, v, st, co in syl:
        mark = {'1': 'ˈ', '2': 'ˌ', '0': ''}[st] if len(syl) > 1 else ''
        vow = WEAK.get(v, V[v]) if st == '0' else V[v]
        out += mark + ''.join(C[x] for x in on) + vow + ''.join(C[x] for x in co)
    out = re.sub('ɚ([ˈˌ]?)(?=[aeiouæɑɔəɪʊʌɝ])', r'ə\1r', out)   # sælɚi -> sæləri
    return re.sub('^ˌ(ɪ[nmɡ]?)ˈ', r'\1ˈ', out)                    # ˌɪnˈsted -> ɪnˈsted


def ipa(text, pos, cmu, missing):
    if (text, pos) in OVERRIDE:
        return f'/{OVERRIDE[(text, pos)]}/'
    words = re.findall(r"[a-z']+", text.lower())
    out = []
    for i, w in enumerate(words):
        if len(words) > 1 and w in WEAKFORM and i < len(words) - 1:
            out.append(WEAKFORM[w])
        elif w in FIX:
            out.append(FIX[w])
        elif w in cmu:
            out.append(to_ipa(cmu[w]))
        else:
            missing.append(w)
    return '/' + ' '.join(out) + '/'


def main():
    cmu = load_cmu(sys.argv[1])
    items, errors, missing, seen = [], [], [], set()
    for f in sorted((ROOT / 'tool/data').glob('*.txt')):
        phrase = f.stem.startswith('phrases')
        topic0 = 'social' if phrase else f.stem[6:]
        topic0 = FILE_TOPIC.get(topic0, topic0)
        for n, line in enumerate(f.read_text(encoding='utf-8').splitlines(), 1):
            if not line.strip():
                continue
            p = [x.strip() for x in line.split('|')]
            where = f'{f.name}:{n}'
            if phrase:
                if len(p) == 5:
                    p.insert(2, topic0)
                if len(p) != 6:
                    errors.append(f'{where}: sai số cột'); continue
                text, level, topic, mean, ex, exv = p
                pos = 'phrase'
            else:
                if len(p) != 6:
                    errors.append(f'{where}: sai số cột'); continue
                text, pos, level, mean, ex, exv = p
                topic = topic0
            if not all(p): errors.append(f'{where}: có ô trống')
            if level not in ('A2', 'B1', 'B2'): errors.append(f'{where}: cấp độ {level}')
            if topic not in TOPICS: errors.append(f'{where}: chủ đề {topic}')
            if pos not in ('n', 'v', 'adj', 'adv', 'phrase'): errors.append(f'{where}: từ loại {pos}')
            if text.lower() in seen: errors.append(f'{where}: trùng "{text}"')
            seen.add(text.lower())
            core = text.lower().rstrip('.?!')
            if core not in ex.lower(): errors.append(f'{where}: ví dụ không chứa "{text}"')
            if len(text) > INLINE_MAX:
                inline = text[:INLINE_MAX - 1].rsplit(' ', 1)[0].rstrip(',') + '…'
            else:
                inline = text
            items.append(dict(id=0, kind='phrase' if phrase else 'word', text=text, inline=inline,
                              ipa=ipa(text, pos, cmu, missing), pos=pos, mean=mean, ex=ex, exVi=exv,
                              level=level, topic=topic))
    if missing: errors.append(f'Thiếu trong CMUdict: {sorted(set(missing))}')
    if errors:
        print('\n'.join(errors)); sys.exit(1)
    # id giữ ổn định giữa các lần build: lấy lại id cũ theo text
    out = ROOT / 'assets/words.json'
    old = {i['text']: i['id'] for i in json.loads(out.read_text(encoding='utf-8'))} if out.exists() else {}
    nxt = max(old.values(), default=0) + 1
    for it in items:
        if it['text'] in old: it['id'] = old[it['text']]
        else: it['id'] = nxt; nxt += 1
    out.parent.mkdir(exist_ok=True)
    out.write_text('[\n' + ',\n'.join(json.dumps(i, ensure_ascii=False, separators=(',', ':')) for i in items) + '\n]\n', encoding='utf-8')
    w = sum(i['kind'] == 'word' for i in items)
    print(f'{w} từ + {len(items) - w} cụm')


if __name__ == '__main__':
    main()
