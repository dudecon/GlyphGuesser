# Mastermind like game

from random import choices, sample, shuffle
from time import sleep

DUPLICATES = False
HOWMANY    = True
WHICH      = False
WHERE      = False
NumGlyphs  = 36
SeqLen     = 3
Guesses    = 0
CHAOS_GUESSES = 0

GLYPH_LIBRARY = '''1234567890ABCDEFGHIJKLMNOPQRSTUVWXYZÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖ×ØÙÚÛÜÝÞßàáâãäåæçèéêëìíîïðñòóôõö÷øùúûüýþÿĀĂĄĆĈĊČĎĐĒĔĖĘĚĜĞĠĢĤĦĨĪĬĮİĲĴĶĸĺļľŀłńņňŊŌŎŐŒŔŖŘŚŜŞŠŢŤŦŨŪŬŮŰŲŴŶŸŹŻŽſƀƁƂƃƄƅƆƇƈƉƊƋƌƍƎƏƐƑƒƓƔƕƖƗƘƙƚƛƜƝƞƟƠơƢƣƤƥƦƧƨƩƪƫƬƭƮƯưƱƲƳƴƵƶƷƸƹƺƻƼƽƾƿǀǁǂǃǄǅǆǇǈǉǊǋǌǍǏǑǓǕǗǙǛǞǠǢǤǦǨǪǬǮǰǱǴǶǷǸǺǼǾȀȂȄȆȈȊȌȎȐȒȔȖȘȚȜȞȠȡȢȤȦȨȪȬȮȰȲȴȵȶȷȸȹȺȻȽȾȿɀɁɃɄɅɆɇɈɊɌɎɐɑɒɓɔɕɖɗɘəɚɛɜɝɞɟɠɡɢɣɤɥɦɧɨɩɪɫɬɭɮɯɰɱɲɳɴɵɶɷɸɹɺɻɼɽɾɿʀʁʂʃʄʅʆʇʈʉʊʋʌʍʎʏʐʑʒʓʔʕʖʗʘʙʚʛʜʝʞʟʠʡʢʣʤʥʦʧʨʩʪʫʬʭʮʯʰʱʲʳʴʵʶʷʸʹʺʻʼʽʾʿˀˁ˂˃˄˅ˆˇˈˉˊˋˌˍˎˏːˑ˒˓˔˕˖˗˘˙˚˛˝˞˟ˠˡˢˣˤˬ˭ˮ˯˰˱˲˳˴˵˶˷˸˹˺˻˼˽˾ͰͱͲͳʹ͵Ͷͷͺͻͼͽ;Ϳ΅Ά·ΈΉΊΏΐΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΤΥΦΧΨΩΪΫάέήίΰαβγδεζηθικλμνξοπρςστυφχψωϊϋόύώϏϐϑϒϓϔϕϖϗϘϚϜϞϠϢϤϥϦϧϨϪϬϮϰϱϲϳϴϵ϶ϷϸϹϺϻϼϽϾϿЀЁЂЃЄЅІЇЈЉЊЋЌЍЎЏАБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯљњћќѝўџѠѡѢѣѤѥѦѧѨѩѪѫѬѭѮѯѰѱѲѳѴѵѶѷѸѹѺѻѼѽѾѿҀҁ҂҃҄҅҆҇҈҉ҊҌҎҐҒҔҖҘҚҜҞҠҢҤҦҨҪҬҮҰҲҴҶҸҺҼҾӀӁӃӅӇӉӋӍӐӒӔӖӘӚӜӞӠӢӤӦӨӪӬӮӰӲӴӶӸӺӼӾԀԂԄԆԈԊԌԎԐԒԔԖԘԚԜԞԠԢԤԨԪԬԮԲԳԴԵԶԷԸԹԺԻԼԽԾԿՀՁՂՃՄՅՆՇՈՉՊՋՌՍՎՏՐՑՒՓՔՕՖբգդեզէըթժիլխծկհձղճմյնշոչպջռսվտրցւփքօֆև६'''


def compute_glyphs(num_g, offset=0, randomize=False):
    end = min(len(GLYPH_LIBRARY),offset+num_g)
    if randomize:
        Shuffled = [it for it in GLYPH_LIBRARY]
        shuffle(Shuffled)
        GLYPHS = ''.join(Shuffled[offset:end])
    else: GLYPHS =  GLYPH_LIBRARY[offset:end]
    return GLYPHS


def choose_sequence(seq_len, glyphs):
    if DUPLICATES: newseq = ''.join(choices(glyphs, k=seq_len))
    else:
        seq_len = min(seq_len,len(glyphs))
        newseq = ''.join( sample(glyphs,   seq_len))
    return newseq


def isnumericstr(instr):
    for g in instr:
        if g not in "1234567890": return False
    return True


def isvalidguess(seqtry, true_sequence, glyphs, pr=True):
    seq_len = len(true_sequence)
    numblyphs = len(glyphs)
    if (numblyphs <= 10) and isnumericstr(seqtry) and not isnumericstr(glyphs):
        try:
            seqtry = ''.join([glyphs[(int(it)-1)%numblyphs] for it in seqtry])
            if pr: print(f'   {seqtry} extracted from indicies')
        except: pass
    badglyph = False
    for glph in seqtry:
        if glph not in glyphs:
            print(f"   {glph} is not (currently) a valid glyph")
            badglyph = True
    if badglyph: return False
    guess_len = len(seqtry)
    if guess_len != seq_len:
        if guess_len == 1:
            seqtry = ''.join([seqtry,]*seq_len)
        else:
            print(f"your guess was {guess_len} glyphs long,\n\
but the sequence is {seq_len} long")
            return False
    return seqtry


def numcombos():
    options = NumGlyphs
    combos = NumGlyphs
    for notused in range(SeqLen-1):
        if not DUPLICATES: options -= 1
        combos *= options
    return combos


# Expected guesses of a best play, for the feedback the prompt actually prints.
# WHERE hides WHICH and HOWMANY; WHICH hides HOWMANY. No feedback stays at
# numcombos()//2. See GameGodot/lab/glyph_session.gd for the same model.

_PERM_BULLS = (None, 1.0, 1.5, 2.5, 3.583333333333333, 4.466666666666667)


def _about_int(x):
    if x < 1:
        return 1
    return int(x + 0.5)


def _expected_max_replaced(n, length):
    e = 0.0
    for k in range(n):
        miss = 0.0 if k == 0 else (k / n) ** length
        e += 1.0 - miss
    return e


def _choose_ratio(t, k, n):
    if k <= 0:
        return 1.0
    if t < k or n < k:
        return 0.0
    r = 1.0
    for i in range(k):
        r *= (t - i) / (n - i)
    return r


def _set_query_cost(n, length):
    absent = n - length
    if length <= 0 or absent <= 0:
        return 0.0
    e = 0.0
    j = 0
    while j <= n:
        t = j * length
        p = 0.0
        if t < n - 1:
            p = 1.0 - _choose_ratio(t, length, n) - _choose_ratio(t, absent, n)
        if p <= 0.0 and j > 0:
            break
        e += p
        j += 1
    return e


def _perm_bulls(length):
    if length <= 1:
        return 1.0
    if length < len(_PERM_BULLS):
        return _PERM_BULLS[length]
    import math
    bits = 0.0
    for i in range(2, length + 1):
        bits += math.log(i)
    return 1.8 * bits / math.log(length + 1)


def _histogram_queries(n, length):
    if n <= 1:
        return 1.0
    e = 0.0
    for t in range(0, n - 1):
        inside = 0.0 if t == 0 else (t / n) ** length
        e += 1.0 - inside
    return e


def _arrangement_cost(n, length):
    import math
    if length <= 1 or n <= 1:
        return 0.0
    eln = _expected_ln_multiset(n, length)
    if math.isnan(eln) or math.isinf(eln) or eln <= 1e-9:
        return 0.0
    return 1.8 * eln / math.log(length + 1)


def _binom(n, k):
    if k < 0 or k > n:
        return 0.0
    if k == 0 or k == n:
        return 1.0
    if k > n - k:
        k = n - k
    r = 1.0
    for i in range(k):
        r *= (n - i) / (i + 1)
    return r


def _howmany_dup_cost(n, length):
    """Strategy cost, or None when the sum is too wide to trust."""
    import math
    if length <= 1:
        return (n + 1) / 2
    if n <= 1:
        return 1.0
    if length > 12 or n > 14 or length * math.log(n) > math.log(1e15):
        return None
    space = n ** length
    total = 0.0
    mass = 0.0
    for s in range(1, min(n, length) + 1):
        sur = 0.0
        for i in range(0, s + 1):
            sgn = -1.0 if (s - i) % 2 else 1.0
            term = 0.0 if i == 0 else i ** length
            sur += sgn * _binom(s, i) * term
        if sur < 0.0:
            sur = 0.0
        p = _binom(n, s) * sur / space
        mass += p
        cost = (n + 1) / 2 if s == 1 else n + (sur + 1) / 2
        total += p * cost
    if mass < 0.98:
        return None
    return total


def _pack_small(value, hinted, expose):
    return {"text": str(_about_int(value)), "huge": False, "expose": expose, "hinted": hinted, "value": value}


def _with_hint(blind):
    return {"text": blind["text"], "huge": blind["huge"], "expose": 0, "hinted": True, "value": blind["value"]}


def _active_mode():
    if WHERE:
        return "where"
    if WHICH:
        return "which"
    if HOWMANY:
        return "howmany"
    return "none"


def _blind_pack(n, length, dups):
    if length <= 1 or n <= 1:
        return _pack_small((float(n) + 1.0) / 2.0, False, 0)
    cur = float(n)
    acc = n
    use_str = False
    for step in range(1, length):
        factor = n if dups else n - step
        if factor <= 0:
            return _pack_small(1.0, False, 0)
        if not use_str and cur > 9007199254740992.0 / float(factor):
            use_str = True
            acc = int(cur)
        if use_str:
            acc *= factor
        else:
            cur *= float(factor)
    if use_str:
        return {"text": str(acc // 2), "huge": True, "expose": 0, "hinted": False, "value": 0.0}
    return _pack_small((cur + 1.0) / 2.0, False, 0)


def _order_value(length):
    if length <= 1:
        return 1.0
    if length > 18:
        return float("inf")
    fact = 1.0
    for i in range(2, length + 1):
        fact *= float(i)
    return (fact + 1.0) / 2.0


def _howmany_nodup_strategy(n, length):
    import math
    if length >= n:
        return _order_value(length)
    comb = 1.0
    for i in range(length):
        comb *= float(n - i) / float(i + 1)
    info = 0.0
    if comb > 1.0:
        info = math.log(comb) / math.log(float(length + 1))
    return 1.35 * info + _order_value(length)


def _fact_int(length):
    acc = 1
    for i in range(2, length + 1):
        acc *= i
    return acc


def _howmany_nodup_huge(n, length):
    import math
    if length >= n:
        return _with_hint(_blind_pack(n, length, False))
    ln_c = 0.0
    for i in range(length):
        ln_c += math.log(float(n - i)) - math.log(float(i + 1))
    info = 0.0
    if ln_c > 0.0:
        info = 1.35 * ln_c / math.log(float(length + 1))
    half = _fact_int(length) // 2
    bump = int(math.floor(info)) + 1
    return {"text": str(half + bump), "huge": True, "expose": 0, "hinted": True, "value": 0.0}


def _ln_fact(m):
    import math
    if m < 2:
        return 0.0
    if m < 40:
        a = 0.0
        for i in range(2, m + 1):
            a += math.log(float(i))
        return a
    x = float(m)
    return x * math.log(x) - x + 0.5 * math.log(math.tau * x) + 1.0 / (12.0 * x) - 1.0 / (360.0 * x * x * x)


def _expected_ln_multiset(n, length):
    import math
    p0 = ((n - 1) / n) ** length
    if p0 == 0.0 or math.isnan(p0):
        return _expected_ln_multiset_wide(n, length)
    ln_fact = 0.0
    for i in range(2, length + 1):
        ln_fact += math.log(float(i))
    acc = 0.0
    mass = p0
    e_ln_c = 0.0
    p = p0
    for k in range(1, length + 1):
        acc += math.log(k)
        p *= (length - k + 1) / k / (n - 1)
        if p == 0.0:
            break
        e_ln_c += p * acc
        mass += p
    if mass > 0.0 and abs(mass - 1.0) > 1e-8:
        e_ln_c /= mass
    return ln_fact - n * e_ln_c


def _expected_ln_multiset_wide(n, length):
    import math
    ln_fact = _ln_fact(length)
    prob = 1.0 / float(n)
    mean = float(length) * prob
    sigma = math.sqrt(max(mean * (1.0 - prob), 1.0))
    rad = int(math.ceil(20.0 * sigma))
    lo = max(int(math.floor(mean)) - rad, 0)
    hi = min(int(math.ceil(mean)) + rad, length)
    ln_pk = _ln_fact(length) - _ln_fact(lo) - _ln_fact(length - lo)
    if lo > 0:
        ln_pk += float(lo) * math.log(prob)
    if length > lo:
        ln_pk += float(length - lo) * math.log(1.0 - prob)
    e = 0.0
    mass = 0.0
    ln_kfact = _ln_fact(lo)
    for k in range(lo, hi + 1):
        if k > lo:
            ln_pk += math.log(float(length - k + 1)) - math.log(float(k)) + math.log(prob) - math.log(1.0 - prob)
            ln_kfact += math.log(float(k))
        pk = math.exp(ln_pk)
        if math.isnan(pk) or math.isinf(pk):
            continue
        mass += pk
        e += pk * ln_kfact
    if mass > 0.0:
        e /= mass
    return ln_fact - float(n) * e


def _codes(n, length, dups):
    span = 1
    for _i in range(length):
        span *= n
    out = []
    for code in range(span):
        if dups or _injective(code, n, length):
            out.append(code)
    return out


def _injective(code, n, length):
    seen = 0
    v = code
    for _i in range(length):
        bit = 1 << (v % n)
        if seen & bit:
            return False
        seen |= bit
        v //= n
    return True


def _digit(code, i, n):
    v = code
    for _k in range(i):
        v //= n
    return v % n


def _response(guess, secret, mode, n, length):
    if guess == secret:
        return -1
    if mode == "where":
        mask = 0
        for i in range(length):
            if _digit(guess, i, n) == _digit(secret, i, n):
                mask |= 1 << i
        return mask
    have = 0
    v = secret
    for _i in range(length):
        have |= 1 << (v % n)
        v //= n
    if mode == "howmany":
        c = 0
        for i in range(length):
            if have & (1 << _digit(guess, i, n)):
                c += 1
        return c
    echo = 0
    bulls = 0
    for i in range(length):
        if _digit(guess, i, n) == _digit(secret, i, n):
            bulls += 1
        if have & (1 << _digit(guess, i, n)):
            echo |= 1 << i
    return bulls * (1 << length) + echo


def _exact_opt(n, length, dups, mode):
    import math
    if n > 16 or length > 6:
        return -1.0
    span = 1
    for _i in range(length):
        if span > 200:
            return -1.0
        span *= n
    if span > 200:
        return -1.0
    secrets = _codes(n, length, dups)
    count = len(secrets)
    if count == 0 or count > 40:
        return -1.0
    guesses = secrets if dups else _codes(n, length, True)
    if len(guesses) > 200:
        return -1.0
    rows = []
    for g in guesses:
        rows.append([_response(g, secret, mode, n, length) for secret in secrets])
    memo = {}

    def popcount(mask):
        c = 0
        m = mask
        while m:
            c += m & 1
            m >>= 1
        return c

    def state(mask):
        if mask in memo:
            return memo[mask]
        nitem = popcount(mask)
        if nitem <= 1:
            memo[mask] = 1.0
            return 1.0
        items = []
        walk = mask
        si = 0
        while walk:
            if walk & 1:
                items.append(si)
            walk >>= 1
            si += 1
        best = float("inf")
        for row in rows:
            buckets = {}
            for idx in items:
                r = row[idx]
                if r == -1:
                    continue
                buckets[r] = buckets.get(r, 0) | (1 << idx)
            extra = 0.0
            bad = False
            for sub in buckets.values():
                pc = popcount(sub)
                if pc == nitem:
                    bad = True
                    break
                extra += pc / float(nitem) * state(sub)
            if not bad:
                best = min(best, 1.0 + extra)
        memo[mask] = best
        return best

    value = state((1 << count) - 1)
    if math.isnan(value) or math.isinf(value) or value < 1.0:
        return -1.0
    return value


_INVERSE_CAP = 1000000


def _budget_ok(guesses):
    import math
    return not math.isnan(guesses) and guesses >= 1.0


def _within_budget(pack, guesses):
    import math
    if pack["huge"]:
        digits = str(pack["text"])
        if digits.startswith("-") or digits == "":
            return False
        lo10 = 10.0 ** (len(digits) - 1)
        hi10 = 10.0 ** len(digits)
        if guesses < lo10:
            return False
        if math.isinf(hi10) or guesses >= hi10:
            return True
        lead = digits[:min(15, len(digits))]
        mag = float(lead) * 10.0 ** (len(digits) - len(lead))
        return mag <= guesses
    return float(pack["value"]) <= guesses


def _fits(glyphs, length, guesses):
    return _within_budget(_optimum_for(glyphs, length, DUPLICATES, _active_mode()), guesses)


def max_glyphs(guesses, length):
    """Largest pool whose expected guesses are at most `guesses`.

    Uses the current duplicate and hint settings. 0 if one glyph is already
    over budget. -1 if every pool still fits.
    """
    import math
    guesses = float(guesses)
    length = int(length)
    if length < 1 or not _budget_ok(guesses):
        return 0
    if math.isinf(guesses):
        return -1
    if not _fits(1, length, guesses):
        return 0
    lo = 1
    hi = 1
    while _fits(hi, length, guesses):
        if hi >= _INVERSE_CAP:
            return -1
        lo = hi
        nxt = hi * 2
        if nxt > _INVERSE_CAP or nxt < hi:
            nxt = _INVERSE_CAP
        if nxt == hi:
            return -1
        hi = nxt
    while lo + 1 < hi:
        mid = lo + (hi - lo) // 2
        if _fits(mid, length, guesses):
            lo = mid
        else:
            hi = mid
    return lo


def max_length(guesses, glyphs):
    """Longest secret whose expected guesses are at most `guesses`.

    0 if a one-glyph secret is over budget. -1 if every length fits.
    With duplicates off the length stops at the pool size.
    """
    import math
    guesses = float(guesses)
    glyphs = int(glyphs)
    if glyphs < 1 or not _budget_ok(guesses):
        return 0
    if math.isinf(guesses):
        return -1
    if not _fits(glyphs, 1, guesses):
        return 0
    if glyphs <= 1 or (DUPLICATES and _active_mode() == "where" and guesses >= float(glyphs)):
        return -1
    limit = glyphs if not DUPLICATES else _INVERSE_CAP
    lo = 1
    hi = 1
    while _fits(glyphs, hi, guesses):
        if hi >= limit:
            return glyphs if not DUPLICATES else -1
        lo = hi
        nxt = hi * 2
        if nxt > limit or nxt < hi:
            nxt = limit
        if nxt == hi:
            break
        hi = nxt
    if _fits(glyphs, hi, guesses):
        return glyphs if not DUPLICATES else -1
    while lo + 1 < hi:
        mid = lo + (hi - lo) // 2
        if _fits(glyphs, mid, guesses):
            lo = mid
        else:
            hi = mid
    return lo


def _optimum_pack():
    return _optimum_for(NumGlyphs, SeqLen, DUPLICATES, _active_mode())


def _optimum_for(glyphs, length_in, dups, mode):
    import math
    n = max(int(glyphs), 1)
    length = max(int(length_in), 1)
    if not dups and length > n:
        length = n
    blind = _blind_pack(n, length, dups)
    if mode == "none" or length <= 1 or n <= 1:
        if length <= 1 or n <= 1:
            return _pack_small((float(n) + 1.0) / 2.0, mode != "none", 0)
        return blind
    expose = 0
    value = 0.0
    if mode == "where":
        if dups:
            value = _expected_max_replaced(n, length)
            if abs(value - float(n)) < 0.05:
                expose = n - 1
        else:
            value = float(length) * float(n + 1) / float(length + 1) - float(length - 1) / 2.0
    else:
        exact = _exact_opt(n, length, dups, mode)
        if exact >= 0.0:
            value = exact
        elif mode == "which" and not dups:
            if length > 18:
                value = _which_nodup_strategy(n, length)
            else:
                value = min(_which_nodup_strategy(n, length), _howmany_nodup_strategy(n, length))
        elif mode == "which":
            value = _histogram_queries(n, length) + _arrangement_cost(n, length)
            hm = _howmany_dup_cost(n, length)
            if hm is not None and hm >= 0.0:
                value = min(value, hm)
        elif not dups:
            if length > 18:
                return _howmany_nodup_huge(n, length)
            value = _howmany_nodup_strategy(n, length)
        else:
            counted = _howmany_dup_cost(n, length)
            if counted is None:
                return _with_hint(blind)
            value = counted
    if not blind["huge"]:
        value = min(value, float(blind["value"]))
    if math.isnan(value) or math.isinf(value):
        return _with_hint(blind)
    if value < 1.0:
        value = 1.0
    return _pack_small(value, True, expose)


def _which_nodup_strategy(n, length):
    found = _set_query_cost(n, length)
    place = _perm_bulls(length)
    if found <= 0.0:
        return place
    return found + place


def optimum_report():
    """Return (text, hinted, expose). text is the 'about' figure."""
    pack = _optimum_pack()
    return (pack["text"], pack["hinted"], pack["expose"])


def _pool_offset():
    if not allglyphs:
        return 0
    at = GLYPH_LIBRARY.find(allglyphs)
    if at >= 0 and GLYPH_LIBRARY[at:at + len(allglyphs)] == allglyphs:
        return at
    return -1


def _install_pool(want):
    global NumGlyphs, allglyphs
    import random
    want = max(1, min(int(want), len(GLYPH_LIBRARY)))
    allglyphs = compute_glyphs(want, 0, True)
    NumGlyphs = len(allglyphs)


def roll_chaos():
    """Random rules, then resize the pool or the secret to CHAOS_GUESSES."""
    global DUPLICATES, HOWMANY, WHICH, WHERE, NumGlyphs, SeqLen
    global allglyphs, secret_sequence, Guesses
    import random
    ceiling = float(CHAOS_GUESSES)
    adjusted_pool = True
    placed = False
    span = min(36, len(GLYPH_LIBRARY))
    for _try in range(48):
        DUPLICATES = random.randrange(2) == 1
        HOWMANY = random.randrange(2) == 1
        WHICH = random.randrange(2) == 1
        WHERE = random.randrange(2) == 1
        pool = random.randrange(2, span + 1)
        length = random.randrange(1, 13)
        adjusted_pool = random.randrange(2) == 1
        if adjusted_pool:
            want = max_glyphs(ceiling, length)
            if want <= 0:
                continue
            if want < 0:
                want = len(GLYPH_LIBRARY)
            SeqLen = length
            _install_pool(want)
        else:
            want = max_length(ceiling, pool)
            if want <= 0:
                continue
            _install_pool(pool)
            SeqLen = want
        placed = True
        break
    if not placed:
        DUPLICATES = False
        HOWMANY = False
        WHICH = False
        WHERE = False
        SeqLen = 1
        want = max_glyphs(ceiling, 1)
        if want <= 0:
            want = 1
        elif want < 0:
            want = len(GLYPH_LIBRARY)
        _install_pool(want)
        adjusted_pool = True
    secret_sequence = choose_sequence(SeqLen, allglyphs)
    SeqLen = len(secret_sequence)
    NumGlyphs = len(allglyphs)
    Guesses = 0
    print(f"chaos rules, target {CHAOS_GUESSES} guesses")
    if DUPLICATES:
        print("the sequence may contain duplicate glyphs")
    else:
        print("no duplicate glyphs in the sequence")
    if WHERE:
        print("correct glyph positions shown")
    elif WHICH:
        print("correct glyphs shown")
    elif HOWMANY:
        print("number of correct glyphs shown")
    else:
        print("no hints shown")
    if adjusted_pool:
        print("the pool was adjusted to the target")
    else:
        print("the secret length was adjusted to the target")
    print(f"there are now {NumGlyphs} glyphs:")
    print(allglyphs)
    print(f"the sequence is {SeqLen} glyphs long.")


def apply_difficulty(text):
    """Size the pool (P) or the secret (S) up to a guess ceiling.

    Prints the same lines as the lab. Returns True when the board changes.
    """
    global NumGlyphs, SeqLen, allglyphs, secret_sequence, Guesses
    selection = text.split()
    try:
        ceiling = int(selection[0])
        axis = selection[1][0].upper()
    except Exception:
        print("errorǃ difficulty is still unset")
        return False
    if ceiling < 1 or axis not in ("P", "S"):
        print("errorǃ difficulty is still unset")
        return False
    global CHAOS_GUESSES
    CHAOS_GUESSES = 0
    if axis == "P":
        want = max_glyphs(ceiling, SeqLen)
        if want == 0:
            print("errorǃ there are still")
            print(f"{NumGlyphs} glyphs")
            return False
        if want < 0:
            want = len(GLYPH_LIBRARY)
        off = _pool_offset()
        if off < 0:
            want = min(want, len(GLYPH_LIBRARY))
            allglyphs = compute_glyphs(want, 0, True)
        else:
            want = min(want, len(GLYPH_LIBRARY) - off)
            allglyphs = compute_glyphs(want, off)
        if not allglyphs:
            print("errorǃ there are still")
            print(f"{NumGlyphs} glyphs")
            return False
        NumGlyphs = len(allglyphs)
        secret_sequence = choose_sequence(SeqLen, allglyphs)
        SeqLen = len(secret_sequence)
        Guesses = 0
        print(f"maximum difficulty is {ceiling} guesses")
        print(f"there are now {NumGlyphs} glyphs:")
        print(allglyphs)
        print(f"the sequence is {SeqLen} glyphs long.")
        return True
    want = max_length(ceiling, NumGlyphs)
    if want == 0:
        print("errorǃ sequence is still")
        print(f"{SeqLen} glyphs long")
        return False
    if want < 0:
        print(f"every secret length stays within {ceiling} guesses")
        print("sequence is still")
        print(f"{SeqLen} glyphs long")
        return False
    SeqLen = want
    secret_sequence = choose_sequence(SeqLen, allglyphs)
    SeqLen = len(secret_sequence)
    Guesses = 0
    print(f"maximum difficulty is {ceiling} guesses")
    print("sequence is now")
    print(f"{SeqLen} glyphs long")
    return True


helpstr = '''Type stuff to guess the secret sequence
% to show the glyph pool
# to toggle showing how many glyphs you guess are in the sequence
@ to toggle showing which glyphs you guess are in the sequence
$ to toggle showing correct glyphs in the correct locations
! to disclose the sequence, and re-roll
+ to set the number of glyphs in the sequence, and re-roll
* to set the size of the glyph pool, and re-roll
^ to toggle duplicate glyphs, does NOT re-roll
= to set a maximum difficulty in guesses, and re-roll
? to set chaos rules for a target number of guesses, and re-roll
& to set to Wordle-like rules (but with nonsense words)
~ to set to big grid rules'''

print(helpstr)
allglyphs = compute_glyphs(NumGlyphs)
secret_sequence = choose_sequence(SeqLen,allglyphs)
lastguess = ''
cmd = '%'
while True:
    if len(cmd) == 0: print(helpstr)
    elif cmd[0] == '%':
        print(f"there are {NumGlyphs} glyphs, as follows:")
        print(''.join(allglyphs))
        print(f'the secret sequence is {SeqLen} glyphs long')
    elif cmd[0] == '#':
        if HOWMANY:
            HOWMANY = False
            print('number of correct glyphs now hidden')
        else:
            HOWMANY = True
            print('number of correct glyphs now shown')
    elif cmd[0] == '@':
        if WHICH:
            WHICH = False
            print('correct glyphs now hidden')
        else:
            WHICH = True
            print('correct glyphs now shown')
    elif cmd[0] == '$':
        if WHERE:
            WHERE = False
            print('correct glyph positions now hidden')
        else:
            WHERE = True
            print('correct glyph positions now shown')
    elif cmd[0] == '~':
        CHAOS_GUESSES = 0
        DUPLICATES = True
        WHERE = True
        WHICH = False
        SeqLen = 60
        NumGlyphs = 6
        allglyphs = compute_glyphs(NumGlyphs, 0, True)
        NumGlyphs = len(allglyphs)
        secret_sequence = choose_sequence(SeqLen, allglyphs)
        SeqLen = len(secret_sequence)
        print(f"there are now {NumGlyphs} glyphs:")
        print(allglyphs)
        print(f"the sequence is {SeqLen} glyphs long.")
    elif cmd[0] == '&':
        CHAOS_GUESSES = 0
        DUPLICATES = True
        WHERE = True
        WHICH = True
        SeqLen = 5
        off = GLYPH_LIBRARY.find('A')
        NumGlyphs = 26
        allglyphs = compute_glyphs(NumGlyphs, off)
        NumGlyphs = len(allglyphs)
        secret_sequence = choose_sequence(SeqLen, allglyphs)
        SeqLen = len(secret_sequence)
        print(f"there are now {NumGlyphs} glyphs:")
        print(allglyphs)
        print(f"the sequence is {SeqLen} glyphs long.")
        print("correct glyph count and location display has been enabled")
        print("also, there may be duplicate glyphs in the sequence")
        Guesses = 0
    elif cmd[0] == '!':
        print(f'the secret sequence was {secret_sequence}')
        secret_sequence = choose_sequence(SeqLen,allglyphs)
        Guesses = 0
    elif cmd[0] == '+':
        try:
            SeqLen = int(input("sequence should be how long? "))
            SeqLen = max(SeqLen, 1)
            secret_sequence = choose_sequence(SeqLen,allglyphs)
            SeqLen = len(secret_sequence)
            print(f"sequence is now\n{SeqLen} glyphs long")
            Guesses = 0
        except:
            print(f"errorǃ sequence is still\n{SeqLen} glyphs long")
    elif cmd[0] == '*':
        print("how many glyphs? ")
        print('follow by a space to select options below')
        print('L to use just the Latin alphabet')
        print('N to use just the alpha-numeric (default)')
        print('G to use the Greek alphabet')
        print('A to use the Armenian alphabet')        
        print('C to use the Cyrillic alphabet')
        print('R to use a random set of glyphs')
        try:
            selection = input("-> ").split()
            NumGlyphs = int(selection[0])
            NumGlyphs = max(NumGlyphs, 2)
            if len(selection) > 1:
                option = selection[1][0].upper()
                if option == 'L': # Latin
                    off = GLYPH_LIBRARY.find('A')
                    NumGlyphs = min(NumGlyphs, 26)
                    allglyphs = compute_glyphs(NumGlyphs, off)
                elif option == 'N': # alpha-numeric
                    off = 0
                    NumGlyphs = min(NumGlyphs, 36)
                    allglyphs = compute_glyphs(NumGlyphs, off)
                elif option == 'G': # Greek
                    off = GLYPH_LIBRARY.find('Α')
                    NumGlyphs = min(NumGlyphs, 23)
                    allglyphs = compute_glyphs(NumGlyphs, off)
                elif option == 'C': # Cyrillic
                    off = GLYPH_LIBRARY.find('А')
                    NumGlyphs = min(NumGlyphs, 32)
                    allglyphs = compute_glyphs(NumGlyphs, off)
                elif option == 'A': # Armenian
                    off = GLYPH_LIBRARY.find('Բ')
                    NumGlyphs = min(NumGlyphs, 36)
                    allglyphs = compute_glyphs(NumGlyphs, off)
                elif option == 'R': # Randomized
                    allglyphs = compute_glyphs(NumGlyphs, 0, True)
                else: allglyphs = compute_glyphs(NumGlyphs)
            else: allglyphs = compute_glyphs(NumGlyphs)
            NumGlyphs = len(allglyphs)
            secret_sequence = choose_sequence(SeqLen,allglyphs)
            Guesses = 0
            SeqLen = len(secret_sequence)
            print(f"there are now {NumGlyphs} glyphs:")
            print(allglyphs)
        except:
            print(f"errorǃ there are still\n{NumGlyphs} glyphs")
    elif cmd[0] == '^':
        if DUPLICATES:
            DUPLICATES = False
            print('no duplicate glyphs allowed in the next sequence')
        else:
            DUPLICATES = True
            print('the next sequence may contain duplicate glyphs')
    elif cmd[0] == '=':
        print('follow by a space and P to size the pool, or S to size the secret')
        apply_difficulty(input('maximum guesses? '))
    elif cmd[0] == '?':
        print('settings, pool, and secret length are randomized, then one of them is sized to the target')
        try:
            target = int(input('target guesses? ').strip())
        except Exception:
            target = 0
        if target < 1:
            print('errorǃ chaos target is still unset')
        else:
            CHAOS_GUESSES = target
            roll_chaos()
    elif isvalidguess(cmd, secret_sequence, allglyphs, False):
        seq = isvalidguess(cmd, secret_sequence, allglyphs, False)
        Guesses += 1
        if seq == secret_sequence:
            print(f"Yes! {seq} is correct! You win!")
            sleep(.5)
            pack = _optimum_pack()
            brute = pack["text"]
            hinted = pack["hinted"]
            expose = pack["expose"]
            if pack["huge"]:
                qual = "just "
                celebrate = not brute.startswith('-')
            else:
                about = pack["value"]
                qual = "just " if Guesses < about / 4 else ("only " if Guesses < about / 2 else '')
                celebrate = Guesses < about / 7
            print(f"You guessed it in {qual}{Guesses} tries.")
            if hinted:
                print(f"It would take about {brute} to bruteforce it with these hints.")
            else:
                print(f"It would take about {brute} to bruteforce it.")
            if expose == 1:
                print("1 guess exposes every glyph.")
            elif expose > 1:
                print(f"{expose} guesses expose every glyph.")
            if celebrate:
                print('Take a moment to celebrate your victory!')
                sleep(1)
            print('Okay. New sequence generated.')
            if CHAOS_GUESSES > 0:
                roll_chaos()
            else:
                secret_sequence = choose_sequence(SeqLen,allglyphs)
                sleep(.5)
            print('On with the game!')
            lastguess = ''
            Guesses = 0
        else:
            lastguess = seq
            if WHERE:
                goodpositions = '   '
                measuring = "|_._"*(1 + SeqLen//4)
                print(goodpositions + measuring[:SeqLen])
                for i in range(len(secret_sequence)):
                    if secret_sequence[i] == lastguess[i]:
                        goodpositions += lastguess[i]
                    else: goodpositions += " "
                # goodpositions += " are the correct glyphs in the correct locations"
                print(goodpositions)
            if WHICH and not WHERE:
                corgl = ''
                for gl in lastguess:
                    if gl in secret_sequence: corgl += gl
                if len(corgl):
                    if len(corgl)==1:
                        print(f'in your guess only {corgl} is in the sequence')
                    else: print(f'in your guess {corgl} are in the sequence')
                    n = 0
                    for i in range(len(secret_sequence)):
                        if secret_sequence[i] == lastguess[i]:
                            n += 1
                    if n: print(f'and {n} are in the correct location')
                else: print('none of those glyphs are in the sequence')
            elif HOWMANY and not WHERE:
                n = 0
                for gl in lastguess:
                    if gl in secret_sequence: n += 1
                print(f'{n} of your glyphs are in the sequence')
            elif not WHERE:
                print("that's not correct")
    else: print(helpstr)
    cmd = input('-> ')
