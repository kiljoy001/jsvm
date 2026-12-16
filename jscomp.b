implement JsComp;

# A small JavaScript front end for the VM's eval/Function support.
# It tokenizes, parses and emits the same bytecode family that run()
# already executes.  It is intentionally self-contained: no C, no
# host process, no second copy of the language runtime.

include "sys.m";
	sys: Sys;
include "jsread.m";
include "jsmeta.m";
	meta: JsMeta;
include "jscomp.m";
include "math.m";
	mt: Math;
rc: ref JsRead->R;

# ---------------- tokens ----------------

TK_EOF, TK_ID, TK_NUM, TK_STR, TK_PUNC, TK_BIG, TK_REG, TK_TMPL: con iota;

Tok: adt {
	k:	int;
	s:	string;
	raw:	string;
	rv:	real;
	iv:	int;
	nl:	int;
	p0:	int;
	p1:	int;
	esc:	int;
};

# ---------------- AST ----------------

NK_NUM, NK_STR, NK_IDENT, NK_THIS, NK_NULL, NK_TRUE, NK_FALSE,
NK_ARRAY, NK_OBJECT, NK_PROP, NK_FUNC, NK_CALL, NK_NEW, NK_MEMBER,
NK_INDEX, NK_UN, NK_PRE, NK_POST, NK_BIN, NK_LOGIC, NK_ASSIGN,
NK_COND, NK_SEQ, NK_VAR, NK_DECL, NK_FUNCDECL, NK_IF, NK_WHILE,
NK_DOWHILE, NK_FOR, NK_FORIN, NK_BLOCK, NK_RETURN, NK_BREAK,
NK_CONTINUE, NK_THROW, NK_TRY, NK_EMPTY, NK_PROGRAM, NK_SWITCH,
NK_CASE, NK_LABEL, NK_DIMPORT, NK_ARROW, NK_CLASS, NK_CELT,
NK_CLASSDECL, NK_SUPERCALL, NK_FIELDINIT, NK_GETTHIS,
NK_SUPER, NK_NEWTARGET, NK_PRIVMEMBER, NK_WITH, NK_REST, NK_REGEX,
NK_SPREAD, NK_AWAIT, NK_YIELD, NK_TMPL,
NK_IMPORT, NK_EXPORT, NK_IMP, NK_EXPORTSPEC, NK_IMPORTMETA,
NK_VOID: con iota;

Node: adt {
	k:	int;
	s:	string;
	s2:	string;
	iv:	int;
	rv:	real;
	a,b,c,d:	ref Node;
	kids:	array of ref Node;
	n:	int;
	cap:	int;
	paren:	int;
	opt:	int;
	src:	string;
	gl:	int;
	ix:	int;
	mgl:	int;
	fa:	int;
	asg:	int;
	fb:	int;
	ohere:	int;
	optany:	int;
	usingk:	int;
	dup:	int;
	esc:	int;
	ax:	array of string;
};

F_GEN: con 16r1000;
F_ASYNC: con 16r2000;
F_METHOD: con 16r4000;
F_NAMEDEXPR: con 16r8000;

# eval/function capability bits (evallow and native Func.flags)
EV_NEWTARGET: con 16r800;
EV_SUPERCALL: con 4;
EV_SUPERPROP: con 16r100;
EV_ARGUMENTS: con 16r200;

OF_COMPUTED: con 1;
OF_METHOD: con 2;
OF_GET: con 4;
OF_SET: con 8;
OF_KINDMASK: con 12;
OF_COLON: con 16;
OF_SHORTHAND_DEFAULT: con 32;

mknode(k: int): ref Node
{
	n := ref Node;
	n.k = k;
	return n;
}

isUseStrictNode(n: ref Node): int
{
	if(n == nil || n.k != NK_STR || n.s != "use strict")
		return 0;
	if((n.iv & 8) != 0)
		return 0;
	return 1;
}

mkid(s: string): ref Node
{
	n := mknode(NK_IDENT);
	n.s = s;
	return n;
}

mknum(iv: int, rv: real): ref Node
{
	n := mknode(NK_NUM);
	n.iv = iv;
	n.rv = rv;
	n.n = 1;
	return n;
}

mkstrn(s: string): ref Node
{
	n := mknode(NK_STR);
	n.s = s;
	return n;
}

listadd(a: array of ref Node, n: int, v: ref Node): array of ref Node
{
	na := array[n + 1] of ref Node;
	for(i := 0; i < n; i++)
		na[i] = a[i];
	na[n] = v;
	return na;
}

listjoin(a: array of ref Node, n: int, b: array of ref Node, m: int): array of ref Node
{
	na := array[n + m] of ref Node;
	for(i := 0; i < n; i++)
		na[i] = a[i];
	for(i = 0; i < m; i++)
		na[n + i] = b[i];
	return na;
}

nodeadd(n: ref Node, v: ref Node)
{
	if(n.n >= n.cap){
		nc := n.cap * 2;
		if(nc < 8)
			nc = 8;
		na := array[nc] of ref Node;
		for(i := 0; i < n.n; i++)
			na[i] = n.kids[i];
		n.kids = na;
		n.cap = nc;
	}
	n.kids[n.n] = v;
	n.n++;
}

# ---------------- tokenizer ----------------

TOKCH: con 65536;

TokChunk: adt {
	k:	array of byte;
	aux:	array of int;
	raw:	array of int;
	iv:	array of int;
	nl:	array of byte;
	esc:	array of byte;
	p0:	array of int;
	p1:	array of int;
};

tokchunks: array of ref TokChunk;
toknch: int;
tokstrs: array of string;
toknstr: int;
tokstrcap: int;
punctab: array of string;
ntok: int;
tmplBr: array of int;
ntmpl: int;
tp: int;
perr: string;
srcs: string;
lexp0: int;
lexp1: int;
lexca: int;
lexcg: int;
lexsn: int;
lexsa: array of int;
lexsg: array of int;
# capabilities inherited by eval code: 0x40 new.target, 0x80 super(),
# 0x100 super.prop, 0x200 arguments
evallow: int;
evalinit: int;
noarguments: int;
has_evalactive: int;
forceRename: int;
annexnames: array of string;
cvskipfunc: int;
optshifttrue: int;
topnames: array of string;
nbfn: int;
ncatch: int;
catchOrig: array of string;
catchHidden: array of string;
catchStart: array of int;
catchN: array of int;
blkOrig: array of string;
blkHidden: array of string;
blkStart: array of int;
blkN: array of int;
classdepth: int;
classderive: int;
tmplsite: int;
compilegen: int;
compgenctr: int;
pendingclassname: string;
asyncparse: int;
genparse: int;
inparams: int;
noyield: int;
noin: int;
evalhomev: JsRead->V;
evalsuperv: JsRead->V;
has_evalhome: int;
has_evalsuper: int;
evalprivs: array of string;
nevalpriv: int;
usingok: int;
single_stmt: int;
moduleparse: int;
staticdepth: int;
lexmodule: int;
modout: ref JsRead->Mod;

evalprivhas(name: string): int
{
	for(i := 0; i < nevalpriv; i++)
		if(evalprivs[i] == name)
			return 1;
	return 0;
}

idLoaded: int;
idStartTab: array of int;
idStartN: int;
idContTab: array of int;
idContN: int;

idRead32(b: array of byte, p: int, n: int): int
{
	if(p < 0 || p + 4 > n)
		return 0;
	return (int b[p] << 24) | (int b[p+1] << 16) |
		(int b[p+2] << 8) | int b[p+3];
}

idTableLoad()
{
	if(idLoaded != 0)
		return;
	idLoaded = 1;
	if(sys == nil)
		return;
	fd := sys->open("/lib/regexprops", Sys->OREAD);
	if(fd == nil)
		return;
	all := array[2097152] of byte;
	sz := sys->pread(fd, all, len all, big 0);
	if(sz <= 8 || all[0] != byte 'R' || all[1] != byte 'X' ||
	   all[2] != byte 'P' || all[3] != byte '2')
		return;
	n := idRead32(all, 4, sz);
	if(n <= 0 || n > 100000)
		return;
	p := 8;
	for(i := 0; i < n; i++){
		if(p + 2 > sz)
			return;
		nl := (int all[p] << 8) | int all[p+1];
		p += 2;
		if(nl <= 0 || p + nl + 4 > sz)
			return;
		nm := string all[p:p+nl];
		p += nl;
		off := idRead32(all, p, sz);
		p += 4;
		if(nm != "ID_Start" && nm != "ID_Continue")
			continue;
		nr := idRead32(all, off, sz);
		if(nr < 0 || off + 4 + 8 * nr > sz)
			continue;
		tab := array[2 * nr] of int;
		q := off + 4;
		for(j := 0; j < nr; j++){
			tab[2*j] = idRead32(all, q, sz);
			tab[2*j+1] = idRead32(all, q + 4, sz);
			q += 8;
		}
		if(nm == "ID_Start"){
			idStartTab = tab;
			idStartN = nr;
		}else{
			idContTab = tab;
			idContN = nr;
		}
	}
}

idInRanges(tab: array of int, nr: int, cp: int): int
{
	lo := 0;
	hi := nr - 1;
	while(lo <= hi){
		mid := (lo + hi) / 2;
		f := tab[2*mid];
		l := tab[2*mid+1];
		if(cp < f)
			hi = mid - 1;
		else if(cp > l)
			lo = mid + 1;
		else
			return 1;
	}
	return 0;
}

isalpha(c: int): int
{
	if((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
	   c == '_' || c == '$')
		return 1;
	if(c < 128)
		return 0;
	if(idStartTab == nil)
		idTableLoad();
	if(idStartTab != nil && idInRanges(idStartTab, idStartN, c) != 0)
		return 1;
	if((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
	   c == '_' || c == '$' || c == 16r2118 || c == 16r212E ||
	   c == 16r309B || c == 16r309C)
		return 1;
	if((c >= 16r88F && c <= 16r88F) ||
	   (c >= 16rC5C && c <= 16rC5C) ||
	   (c >= 16rCDC && c <= 16rCDC) ||
	   (c >= 16rA7CE && c <= 16rA7CF) ||
	   (c >= 16rA7D2 && c <= 16rA7D2) ||
	   (c >= 16rA7D4 && c <= 16rA7D4) ||
	   (c >= 16rA7F1 && c <= 16rA7F1) ||
	   (c >= 16r10940 && c <= 16r10959) ||
	   (c >= 16r10EC5 && c <= 16r10EC7) ||
	   (c >= 16r11DB0 && c <= 16r11DDB) ||
	   (c >= 16r16EA0 && c <= 16r16EB8) ||
	   (c >= 16r16EBB && c <= 16r16ED3) ||
	   (c >= 16r16FF2 && c <= 16r16FF6) ||
	   (c >= 16r187F8 && c <= 16r187FF) ||
	   (c >= 16r18D09 && c <= 16r18D1E) ||
	   (c >= 16r18D80 && c <= 16r18DF2) ||
	   (c >= 16r1E6C0 && c <= 16r1E6DE) ||
	   (c >= 16r1E6E0 && c <= 16r1E6E2) ||
	   (c >= 16r1E6E4 && c <= 16r1E6E5) ||
	   (c >= 16r1E6E7 && c <= 16r1E6ED) ||
	   (c >= 16r1E6F0 && c <= 16r1E6F4) ||
	   (c >= 16r1E6FE && c <= 16r1E6FF) ||
	   (c >= 16r2B73A && c <= 16r2B73F) ||
	   (c >= 16r2CEA2 && c <= 16r2CEAD) ||
	   (c >= 16r323B0 && c <= 16r33479))
		return 1;
	return 0;
}

isdigit(c: int): int
{
	return c >= '0' && c <= '9';
}

isalnum(c: int): int
{
	if(isalpha(c) || isdigit(c) || c == 16r200C || c == 16r200D)
		return 1;
	if(c < 128)
		return 0;
	if(idContTab == nil)
		idTableLoad();
	if(idContTab != nil && idInRanges(idContTab, idContN, c) != 0)
		return 1;
	if(c == 16rB7 || c == 16r387 ||
	   (c >= 16r1369 && c <= 16r1371) || c == 16r19DA)
		return 1;
	if((c >= 16r1ACF && c <= 16r1ADD) ||
	   (c >= 16r1AE0 && c <= 16r1AEB) ||
	   (c >= 16r10EFA && c <= 16r10EFB) ||
	   (c >= 16r11B60 && c <= 16r11B67) ||
	   (c >= 16r11DE0 && c <= 16r11DE9) ||
	   (c >= 16r1E6E3 && c <= 16r1E6E3) ||
	   (c >= 16r1E6E6 && c <= 16r1E6E6) ||
	   (c >= 16r1E6EE && c <= 16r1E6EF) ||
	   (c >= 16r1E6F5 && c <= 16r1E6F5))
		return 1;
	return 0;
}

tokslot(): (ref TokChunk, int)
{
	bi := ntok / TOKCH;
	if(bi >= toknch){
		if(toknch >= len tokchunks){
			nc := len tokchunks * 2;
			if(nc < 4)
				nc = 4;
			na := array[nc] of ref TokChunk;
			for(i := 0; i < toknch; i++)
				na[i] = tokchunks[i];
			tokchunks = na;
		}
		c := ref TokChunk;
		c.k = array[TOKCH] of byte;
		c.aux = array[TOKCH] of int;
		c.raw = array[TOKCH] of int;
		c.iv = array[TOKCH] of int;
		c.nl = array[TOKCH] of byte;
		c.esc = array[TOKCH] of byte;
		c.p0 = array[TOKCH] of int;
		c.p1 = array[TOKCH] of int;
		tokchunks[toknch] = c;
		toknch++;
	}
	return (tokchunks[bi], ntok % TOKCH);
}

tokkind(i: int): int
{
	if(i < 0 || i >= ntok)
		return TK_EOF;
	return int tokchunks[i / TOKCH].k[i % TOKCH];
}

tokauxget(i: int): int
{
	if(i < 0 || i >= ntok)
		return -1;
	return tokchunks[i / TOKCH].aux[i % TOKCH];
}

tokivget(i: int): int
{
	if(i < 0 || i >= ntok)
		return 0;
	return tokchunks[i / TOKCH].iv[i % TOKCH];
}

toknlget(i: int): int
{
	if(i < 0 || i >= ntok)
		return 0;
	return int tokchunks[i / TOKCH].nl[i % TOKCH];
}

tokescget(i: int): int
{
	if(i < 0 || i >= ntok)
		return 0;
	return int tokchunks[i / TOKCH].esc[i % TOKCH];
}

tokescset(i: int, v: int)
{
	if(i >= 0 && i < ntok)
		tokchunks[i / TOKCH].esc[i % TOKCH] = byte v;
}

tokp0get(i: int): int
{
	if(i < 0 || i >= ntok)
		return 0;
	return tokchunks[i / TOKCH].p0[i % TOKCH];
}

tokp1get(i: int): int
{
	if(i < 0 || i >= ntok)
		return 0;
	return tokchunks[i / TOKCH].p1[i % TOKCH];
}

strpooladd(s: string): int
{
	if(s == "")
		return -1;
	if(toknstr >= tokstrcap){
		nc := tokstrcap * 2;
		if(nc < 64)
			nc = 64;
		na := array[nc] of string;
		for(i := 0; i < toknstr; i++)
			na[i] = tokstrs[i];
		tokstrs = na;
		tokstrcap = nc;
	}
	tokstrs[toknstr] = s;
	toknstr++;
	return toknstr - 1;
}

puttok(k: int, s: string, iv: int, rv: real, nl: int)
{
	(c, j) := tokslot();
	c.k[j] = byte k;
	c.aux[j] = strpooladd(s);
	c.raw[j] = -1;
	c.iv[j] = iv;
	c.nl[j] = byte nl;
	c.esc[j] = byte 0;
	c.p0[j] = lexp0;
	c.p1[j] = lexp1;
	ntok++;
}

puttokp(pi: int, iv: int, nl: int)
{
	(c, j) := tokslot();
	c.k[j] = byte TK_PUNC;
	c.aux[j] = pi;
	c.raw[j] = -1;
	c.iv[j] = iv;
	c.nl[j] = byte nl;
	c.esc[j] = byte 0;
	c.p0[j] = lexp0;
	c.p1[j] = lexp1;
	ntok++;
}

tokrawset(i: int, s: string)
{
	if(i >= 0 && i < ntok)
		tokchunks[i / TOKCH].raw[i % TOKCH] = strpooladd(s);
}

tokrawget(i: int): string
{
	if(i < 0 || i >= ntok)
		return "";
	ci := i / TOKCH;
	cj := i % TOKCH;
	if(int tokchunks[ci].k[cj] != TK_TMPL)
		return "";
	ri := tokchunks[ci].raw[cj];
	if(ri >= 0 && ri < toknstr)
		return tokstrs[ri];
	return "";
}

tokstr(i: int): string
{
	if(i < 0 || i >= ntok)
		return "";
	ci := i / TOKCH;
	cj := i % TOKCH;
	k := int tokchunks[ci].k[cj];
	if(k == TK_PUNC){
		pi := tokchunks[ci].aux[cj];
		if(pi >= 0 && pi < len punctab)
			return punctab[pi];
		return "";
	}
	if(k == TK_EOF)
		return "";
	si := tokchunks[ci].aux[cj];
	if(si >= 0 && si < toknstr)
		return tokstrs[si];
	return "";
}

tokget(i: int): Tok
{
	t: Tok;
	if(i < 0 || i >= ntok){
		t.k = TK_EOF;
		t.s = "";
		t.raw = "";
		t.rv = 0.0;
		t.iv = 0;
		t.nl = 0;
		t.p0 = 0;
		t.p1 = 0;
		t.esc = 0;
		return t;
	}
	ci := i / TOKCH;
	cj := i % TOKCH;
	c := tokchunks[ci];
	t.k = int c.k[cj];
	t.s = tokstr(i);
	t.raw = "";
	if(t.k == TK_TMPL)
		t.raw = tokrawget(i);
	t.rv = 0.0;
	t.iv = c.iv[cj];
	t.nl = int c.nl[cj];
	t.p0 = c.p0[cj];
	t.p1 = c.p1[cj];
	t.esc = int c.esc[cj];
	if(t.k == TK_NUM){
		ishex := 0;
		if(len t.s >= 2 && t.s[0] == '0' &&
		   (t.s[1] == 'x' || t.s[1] == 'X'))
			ishex = 1;
		(ivx, rvx) := numvaltxt(t.s, ishex);
		t.rv = rvx;
	}
	return t;
}

haspre(i: int, p: string): int
{
	if(i + len p > len srcs)
		return 0;
	return srcs[i:i+len p] == p;
}

hexval(c: int): int
{
	if(c >= '0' && c <= '9')
		return c - '0';
	if(c >= 'a' && c <= 'f')
		return c - 'a' + 10;
	if(c >= 'A' && c <= 'F')
		return c - 'A' + 10;
	return -1;
}

normraw(src: string, a: int, b: int): string
{
	out := "";
	i := a;
	while(i < b){
		ch := src[i];
		if(ch == '\r'){
			if(i + 1 < b && src[i+1] == '\n')
				i += 2;
			else
				i++;
			out += "\n";
			continue;
		}
		out += src[i:i+1];
		i++;
	}
	return out;
}

scantmpl(src: string, st: int): (string, string, int, int, string)
{
	n := len src;
	i := st;
	out := "";
	bad := 0;
	while(i < n){
		ch := src[i];
		if(ch == '`'){
			i++;
			return (out, normraw(src, st, i - 1),
				(bad << 2), i, "");
		}
		if(ch == '$' && i + 1 < n && src[i+1] == '{'){
			i += 2;
			return (out, normraw(src, st, i - 2),
				1 | (bad << 2), i, "");
		}
		if(ch == '\r'){
			i++;
			if(i < n && src[i] == '\n')
				i++;
			out += "\n";
			continue;
		}
		if(ch == '\n' || ch == 16r2028 || ch == 16r2029){
			out += src[i:i+1];
			i++;
			continue;
		}
		if(ch == '\\'){
			if(i + 1 >= n)
				return ("", "", 0, i,
					"SyntaxError: unterminated template literal");
			e := src[i+1];
			if(e == '\n' || e == 16r2028 || e == 16r2029){
				i += 2;
				continue;
			}
			if(e == '\r'){
				i += 2;
				if(i < n && src[i] == '\n')
					i++;
				continue;
			}
			if(e == 'n') out += "\n";
			else if(e == 't') out += "\t";
			else if(e == 'r') out += "\r";
			else if(e == 'b') out += "\b";
			else if(e == 'f') out += "\f";
			else if(e == 'v') out += "\v";
			else if(e == '0'){
				if(i + 2 < n && int src[i+2] >= '0' &&
				   int src[i+2] <= '9')
					bad = 1;
				else
					out += "\0";
			}else if(e >= '1' && e <= '9'){
				bad = 1;
			}else if(e == 'x'){
				if(i + 3 < n &&
				   hexval(src[i+2]) >= 0 &&
				   hexval(src[i+3]) >= 0){
					out += utf8str(hexval(src[i+2]) * 16 +
						hexval(src[i+3]));
					i += 4;
					continue;
				}
				bad = 1;
			}else if(e == 'u'){
				if(i + 2 < n && src[i+2] == '{'){
					k := i + 3;
					h := 0;
					cont := 0;
					ok := 1;
					while(k < n && src[k] != '}'){
						hv := hexval(src[k]);
						if(hv < 0){
							ok = 0;
							break;
						}
						if(h > (16r10FFFF - hv) / 16){
							ok = 0;
							break;
						}
						h = h * 16 + hv;
						k++;
						cont++;
					}
					if(ok != 0 && cont > 0 && k < n &&
					   src[k] == '}'){
						out += utf8str(h);
						i = k + 1;
						continue;
					}
					bad = 1;
				}else{
					ok := 1;
					h := 0;
					if(i + 5 >= n)
						ok = 0;
					else
						for(j := 0; j < 4; j++){
							hv := hexval(src[i+2+j]);
							if(hv < 0){
								ok = 0;
								break;
							}
							h = h * 16 + hv;
						}
					if(ok != 0){
						out += utf8str(h);
						i += 6;
						continue;
					}
					bad = 1;
				}
			}else{
				out += src[i+1:i+2];
				i += 2;
				continue;
			}
			i += 2;
			continue;
		}
		out += src[i:i+1];
		i++;
	}
	return ("", "", 0, i, "SyntaxError: unterminated template literal");
}

pushtmpl()
{
	na := array[ntmpl + 1] of int;
	for(i := 0; i < ntmpl; i++)
		na[i] = tmplBr[i];
	na[ntmpl] = 0;
	tmplBr = na;
	ntmpl++;
}

rxbad: int;
rgnames: array of string;
rgsigs: array of string;
rgnamesn: int;
propNames: array of string;
propStr: array of int;
propN: int;
propLoaded: int;

propLoad(): int
{
	if(propLoaded != 0)
		return propLoaded == 1;
	propLoaded = -1;
	if(sys == nil)
		sys = load Sys Sys->PATH;
	fd := sys->open("/lib/regexprops", Sys->OREAD);
	if(fd == nil)
		return 0;
	all := array[2097152] of byte;
	sz := sys->pread(fd, all, len all, big 0);
	if(sz <= 8 || all[0] != byte 'R' || all[1] != byte 'X' ||
	   all[2] != byte 'P' || all[3] != byte '2')
		return 0;
	n := (int all[4] << 24) | (int all[5] << 16) |
		(int all[6] << 8) | int all[7];
	if(n <= 0 || n > 100000)
		return 0;
	p := 8;
	names := array[n] of string;
	strs := array[n] of int;
	nn := 0;
	for(i := 0; i < n; i++){
		if(p + 2 > sz)
			return 0;
		nl := (int all[p] << 8) | int all[p+1];
		p += 2;
		if(nl <= 0 || p + nl + 4 > sz)
			return 0;
		names[nn] = string all[p:p+nl];
		p += nl;
		off := (int all[p] << 24) | (int all[p+1] << 16) |
			(int all[p+2] << 8) | int all[p+3];
		p += 4;
		if(off >= 0 && off + 8 <= sz){
			nr := (int all[off] << 24) |
				(int all[off+1] << 16) |
				(int all[off+2] << 8) |
				int all[off+3];
			sp := off + 4 + nr * 8;
			if(nr >= 0 && sp + 4 <= sz){
				ns := (int all[sp] << 24) |
					(int all[sp+1] << 16) |
					(int all[sp+2] << 8) |
					int all[sp+3];
				if(ns > 0)
					strs[nn] = 1;
			}
		}
		nn++;
	}
	propNames = names;
	propStr = strs;
	propN = nn;
	propLoaded = 1;
	return 1;
}

propExists(nm: string): int
{
	if(propLoad() == 0)
		return 1;
	for(i := 0; i < propN; i++)
		if(propNames[i] == nm)
			return 1;
	return 0;
}

propIsString(nm: string): int
{
	if(propLoad() == 0)
		return 0;
	for(i := 0; i < propN; i++)
		if(propNames[i] == nm)
			return propStr[i];
	return 0;
}

rxnameexists(nm: string): int
{
	for(qi := 0; qi < rgnamesn; qi++)
		if(rgnames[qi] == nm)
			return 1;
	return 0;
}

rxgname(pat: string, i: int, uni: int): (int, string)
{
	out := "";
	j := i;
	first := 1;
	if(j >= len pat || pat[j] == '>'){
		rxbad = 1;
		return (-1, "");
	}
	while(j < len pat && pat[j] != '>'){
		c := int pat[j];
		if(c == '\\'){
			if(j + 1 >= len pat || pat[j+1] != 'u'){
				rxbad = 1;
				return (-1, "");
			}
			if(j + 2 < len pat && pat[j+2] == '{'){
				k := j + 3;
				hx := 0;
				cont := 0;
				while(k < len pat && pat[k] != '}'){
					d := hexval(int pat[k]);
					if(d < 0){
						rxbad = 1;
						return (-1, "");
					}
					hx = hx * 16 + d;
					if(hx > 16r10FFFF){
						rxbad = 1;
						return (-1, "");
					}
					k++;
					cont++;
				}
				if(k >= len pat || cont == 0){
					rxbad = 1;
					return (-1, "");
				}
				c = hx;
				j = k + 1;
			}else{
				if(j + 5 >= len pat){
					rxbad = 1;
					return (-1, "");
				}
				hx := 0;
				for(kx := 0; kx < 4; kx++){
					d := hexval(int pat[j+2+kx]);
					if(d < 0){
						rxbad = 1;
						return (-1, "");
					}
					hx = hx * 16 + d;
				}
				j += 6;
				if(hx >= 16rD800 && hx <= 16rDBFF &&
				   j + 5 < len pat && pat[j] == '\\' &&
				   pat[j+1] == 'u' && pat[j+2] != '{'){
					lo := 0;
					okl := 1;
					for(kx = 0; kx < 4; kx++){
						d := hexval(int pat[j+2+kx]);
						if(d < 0){
							okl = 0;
							break;
						}
						lo = lo * 16 + d;
					}
					if(okl != 0 && lo >= 16rDC00 &&
					   lo <= 16rDFFF){
						hx = 16r10000 +
						  ((hx - 16rD800) << 10) +
						  (lo - 16rDC00);
						j += 6;
					}
				}
				c = hx;
			}
		}else{
			j++;
		}
		if(c >= 16rD800 && c <= 16rDFFF){
			rxbad = 1;
			return (-1, "");
		}
		if(first != 0){
			if(isalpha(c) == 0){
				rxbad = 1;
				return (-1, "");
			}
			first = 0;
		}else{
			if(isalnum(c) == 0){
				rxbad = 1;
				return (-1, "");
			}
		}
		out += utf8str(c);
	}
	if(j >= len pat || j == i){
		rxbad = 1;
		return (-1, "");
	}
	return (j + 1, out);
}

rxqlen(pat: string, i: int): int
{
	if(i >= len pat || pat[i] != '{')
		return 0;
	j := i + 1;
	nd := 0;
	minv := big 0;
	while(j < len pat && int pat[j] >= '0' && int pat[j] <= '9'){
		minv = minv * big 10 + big int (pat[j] - '0');
		j++;
		nd++;
	}
	if(nd == 0)
		return 0;
	hasmax := 0;
	maxv: big = big 0;
	if(j < len pat && pat[j] == ','){
		j++;
		while(j < len pat && int pat[j] >= '0' &&
		      int pat[j] <= '9'){
			maxv = maxv * big 10 + big int (pat[j] - '0');
			j++;
			hasmax = 1;
		}
	}
	if(j < len pat && pat[j] == '}'){
		if(hasmax != 0 && maxv < minv)
			return -1;
		return j + 1 - i;
	}
	return 0;
}

rxmodend(body: string, i: int): int
{
	if(i + 1 >= len body || body[i+1] != '?')
		return -1;
	j := i + 2;
	seen := 0;
	on := 1;
	while(j < len body){
		c := int body[j];
		if(c == 'i' || c == 'm' || c == 's'){
			seen = 1;
			j++;
			continue;
		}
		if(c == '-' && on != 0){
			on = 0;
			j++;
			continue;
		}
		if(c == ':' && seen != 0)
			return j + 1;
		return -1;
	}
	return -1;
}

rxncaps(pat: string): int
{
	n := 0;
	i := 0;
	incl := 0;
	cdepth := 0;
	while(i < len pat){
		c := int pat[i];
		if(c == '\\'){
			i += 2;
			continue;
		}
		if(incl != 0){
			if(c == '[')
				cdepth++;
			else if(c == ']'){
				if(cdepth > 0)
					cdepth--;
				else
					incl = 0;
			}
			i++;
			continue;
		}
		if(c == '['){
			incl = 1;
			cdepth = 0;
			i++;
			continue;
		}
		if(c == '('){
			if(rxmodend(pat, i) >= 0)
				;
			else if(i + 1 < len pat && pat[i+1] == '?'){
				if(i + 2 < len pat && pat[i+2] == '<'){
					if(i + 3 < len pat &&
					   (pat[i+3] == '=' ||
					    pat[i+3] == '!'))
						;
					else
						n++;
				}
			}else
				n++;
		}
		i++;
	}
	return n;
}

rxescpat(pat: string, i: int, uni: int, vf: int,
         ngroups: int, incl: int, negclass: int): int
{
	if(i + 1 >= len pat){
		rxbad = 1;
		return -1;
	}
	e := int pat[i+1];
	if(uni != 0){
		if(e == 'q' && vf != 0){
			if(i + 2 >= len pat || pat[i+2] != '{'){
				rxbad = 1;
				return -1;
			}
			j := i + 3;
			cont := 0;
			while(j < len pat && pat[j] != '}'){
				if(pat[j] == '\\'){
					j += 2;
					cont++;
					continue;
				}
				j++;
				cont++;
			}
			if(j >= len pat || cont == 0){
				rxbad = 1;
				return -1;
			}
			return j + 1;
		}
		if(e == 'p' || e == 'P'){
			if(i + 2 >= len pat || pat[i+2] != '{'){
				rxbad = 1;
				return -1;
			}
			j := i + 3;
			cont := 0;
			nm := "";
			while(j < len pat && pat[j] != '}'){
				ch := int pat[j];
				if(!((ch >= 'a' && ch <= 'z') ||
				    (ch >= 'A' && ch <= 'Z') ||
				    (ch >= '0' && ch <= '9') ||
				    ch == '_' || ch == '=')){
					rxbad = 1;
					return -1;
				}
				nm += pat[j:j+1];
				j++;
				cont++;
			}
			if(j >= len pat || cont == 0){
				rxbad = 1;
				return -1;
			}
			if(propExists(nm) == 0){
				rxbad = 1;
				return -1;
			}
			if(propIsString(nm) != 0 &&
			   (vf == 0 || e == 'P' ||
			    (incl != 0 && negclass != 0))){
				rxbad = 1;
				return -1;
			}
			return j + 1;
		}
		if(e == 'x'){
			if(i + 3 >= len pat ||
			   hexval(int pat[i+2]) < 0 ||
			   hexval(int pat[i+3]) < 0){
				rxbad = 1;
				return -1;
			}
			return i + 4;
		}
		if(e == 'u'){
			if(i + 2 < len pat && pat[i+2] == '{'){
				j := i + 3;
				hx := 0;
				cont := 0;
				while(j < len pat && pat[j] != '}'){
					d := hexval(int pat[j]);
					if(d < 0){
						rxbad = 1;
						return -1;
					}
					hx = hx * 16 + d;
					if(hx > 16r10FFFF){
						rxbad = 1;
						return -1;
					}
					j++;
					cont++;
				}
				if(j >= len pat || cont == 0){
					rxbad = 1;
					return -1;
				}
				return j + 1;
			}
			if(i + 5 >= len pat){
				rxbad = 1;
				return -1;
			}
			for(kx := 0; kx < 4; kx++)
				if(hexval(int pat[i+2+kx]) < 0){
					rxbad = 1;
					return -1;
				}
			return i + 6;
		}
		if(e == 'c'){
			if(i + 2 >= len pat){
				rxbad = 1;
				return -1;
			}
			cc := int pat[i+2];
			if(!((cc >= 'a' && cc <= 'z') ||
			     (cc >= 'A' && cc <= 'Z'))){
				rxbad = 1;
				return -1;
			}
			return i + 3;
		}
		if(e == '0'){
			if(i + 2 < len pat && int pat[i+2] >= '0' &&
			   int pat[i+2] <= '9'){
				rxbad = 1;
				return -1;
			}
			return i + 2;
		}
		if(e >= '1' && e <= '9'){
			if(incl != 0){
				rxbad = 1;
				return -1;
			}
			v0 := 0;
			j := i + 1;
			while(j < len pat && int pat[j] >= '0' &&
			      int pat[j] <= '9'){
				v0 = v0 * 10 + (int pat[j] - '0');
				j++;
			}
			if(v0 > ngroups){
				rxbad = 1;
				return -1;
			}
			return j;
		}
		if(e == 'k'){
			if(incl != 0 || i + 2 >= len pat ||
			   pat[i+2] != '<'){
				rxbad = 1;
				return -1;
			}
			j := i + 3;
			cont := 0;
			while(j < len pat && pat[j] != '>'){
				j++;
				cont++;
			}
			if(j >= len pat || cont == 0){
				rxbad = 1;
				return -1;
			}
			return j + 1;
		}
		escok := e == 'd' || e == 'D' || e == 's' || e == 'S' ||
			e == 'w' || e == 'W' || e == 'f' || e == 'n' ||
			e == 'r' || e == 't' || e == 'v' ||
			e == '/' || e == '^' || e == '$' ||
			e == '\\' || e == '.' || e == '*' ||
			e == '+' || e == '?' || e == '(' ||
			e == ')' || e == '[' || e == ']' ||
			e == '{' || e == '}' || e == '|';
		if(e == 'b')
			escok = 1;
		if(e == 'B')
			escok = incl == 0;
		if(incl != 0 && e == '-')
			escok = 1;
		if(escok == 0){
			rxbad = 1;
			return -1;
		}
		return i + 2;
	}
	if(i + 2 < len pat && pat[i+2] == '{' &&
	   (e == 'p' || e == 'P' || e == 'u' || e == 'q' ||
	    e == 'k')){
		j := i + 3;
		while(j < len pat && pat[j] != '}')
			j++;
		if(j < len pat)
			return j + 1;
		return j;
	}
	return i + 2;
}

rxclassscan(pat: string, st: int, uni: int, vf: int,
            ngroups: int, negclass: int): int
{
	j := st + 1;
	neg := negclass;
	if(j < len pat && pat[j] == '^'){
		j++;
		if(vf != 0)
			neg = 1;
	}
	expectAtom := 1;
	prevVal := -1;
	prevSet := 0;
	havePrev := 0;
	prevc := -1;
	while(j < len pat){
		c := int pat[j];
		if(c == ']')
			return j + 1;
		if(vf != 0 && c != '\\'){
			if(c == '(' || c == ')' || c == '{' || c == '}' ||
			   c == '/' || c == '|'){
				rxbad = 1;
				return -1;
			}
			if(expectAtom != 0 && c == '-'){
				rxbad = 1;
				return -1;
			}
			if(c == '&' && j + 1 < len pat &&
			   int pat[j+1] == '&'){
				if(expectAtom != 0 || havePrev == 0){
					rxbad = 1;
					return -1;
				}
				j += 2;
				havePrev = 0;
				expectAtom = 1;
				prevc = -1;
				continue;
			}
			if(c == prevc && (c == '&' || c == '!' ||
			   c == '#' || c == '$' || c == '%' ||
			   c == '*' || c == '+' || c == ',' ||
			   c == '.' || c == ':' || c == ';' ||
			   c == '<' || c == '=' || c == '>' ||
			   c == '?' || c == '@' || c == '`' ||
			   c == '~' || c == '^')){
				rxbad = 1;
				return -1;
			}
			prevc = c;
		}else
			prevc = -1;
		if(expectAtom != 0){
			if(c == '[' && vf != 0){
				nj := rxclassscan(pat, j, uni, vf,
					ngroups, neg);
				if(nj < 0)
					return -1;
				j = nj;
				prevSet = 1;
				prevVal = -1;
				havePrev = 1;
				expectAtom = 0;
				continue;
			}
			if(c == '\\'){
				nj := rxescpat(pat, j, uni, vf,
					ngroups, 1, neg);
				if(nj < 0)
					return -1;
				e := int pat[j+1];
				if(uni != 0 && (e == 'd' || e == 'D' ||
				   e == 's' || e == 'S' || e == 'w' ||
				   e == 'W' || e == 'p' || e == 'P' ||
				   (e == 'q' && vf != 0)))
					prevSet = 1;
				else
					prevSet = 0;
				prevVal = -1;
				havePrev = 1;
				expectAtom = 0;
				j = nj;
				continue;
			}
			prevVal = c;
			prevSet = 0;
			havePrev = 1;
			expectAtom = 0;
			j++;
			continue;
		}
		if(c == '-'){
			if(vf != 0 && j + 1 < len pat &&
			   pat[j+1] == '-'){
				j += 2;
				havePrev = 0;
				expectAtom = 1;
				continue;
			}
			if(j + 1 < len pat && pat[j+1] == ']'){
				j++;
				havePrev = 1;
				prevSet = 0;
				prevVal = '-';
				continue;
			}
			j++;
			if(j >= len pat){
				rxbad = 1;
				return -1;
			}
			nset := 0;
			nval := -1;
			nc := int pat[j];
			if(nc == '[' && vf != 0){
				nj := rxclassscan(pat, j, uni, vf,
					ngroups, neg);
				if(nj < 0)
					return -1;
				j = nj;
				nset = 1;
			}else if(nc == '\\'){
				nj := rxescpat(pat, j, uni, vf,
					ngroups, 1, neg);
				if(nj < 0)
					return -1;
				e := int pat[j+1];
				if(uni != 0 && (e == 'd' || e == 'D' ||
				   e == 's' || e == 'S' || e == 'w' ||
				   e == 'W' || e == 'p' || e == 'P' ||
				   (e == 'q' && vf != 0)))
					nset = 1;
				j = nj;
			}else{
				nval = nc;
				j++;
			}
			if(uni != 0 && (prevSet != 0 || nset != 0)){
				rxbad = 1;
				return -1;
			}
			if(prevVal >= 0 && nval >= 0 && nval < prevVal){
				rxbad = 1;
				return -1;
			}
			prevSet = 1;
			prevVal = -1;
			havePrev = 1;
			expectAtom = 0;
			continue;
		}
		expectAtom = 1;
	}
	rxbad = 1;
	return -1;
}

rxvalidate(pat: string, flags: int): string
{
	rxbad = 0;
	uni := 0;
	if((flags & (16 | 256)) != 0)
		uni = 1;
	vf := 0;
	if((flags & 256) != 0)
		vf = 1;
	ngroups := rxncaps(pat);
	rgnames = nil;
	rgsigs = nil;
	rgnamesn = 0;
	hasNamed := 0;
	pi := 0;
	incl := 0;
	cdepth := 0;
	nd := 0;
	br := array[128] of int;
	while(pi < len pat){
		pc := int pat[pi];
		if(pc == '\\'){
			pi += 2;
			continue;
		}
		if(incl != 0){
			if(pc == '[')
				cdepth++;
			else if(pc == ']'){
				if(cdepth > 0)
					cdepth--;
				else
					incl = 0;
			}
			pi++;
			continue;
		}
		if(pc == '['){
			incl = 1;
			cdepth = 0;
			pi++;
			continue;
		}
		if(pc == '|'){
			if(nd < 128)
				br[nd]++;
			pi++;
			continue;
		}
		if(pc == ')'){
			if(nd > 0)
				nd--;
			pi++;
			continue;
		}
		if(pc == '(' && pi + 2 < len pat &&
		   pat[pi+1] == '?' && pat[pi+2] == '<'){
			if(pi + 3 < len pat &&
			   (pat[pi+3] == '=' || pat[pi+3] == '!')){
				nd++;
				if(nd < 128)
					br[nd] = 0;
				pi += 4;
				continue;
			}
			(nj, nm) := rxgname(pat, pi + 3, uni);
			if(rxbad != 0 || nj < 0)
				return "SyntaxError: invalid regular expression";
			hasNamed = 1;
			sig := "";
			for(bd := 0; bd <= nd && bd < 128; bd++)
				sig += sys->sprint("%d.", br[bd]);
			conflict := 0;
			for(qi2 := 0; qi2 < rgnamesn; qi2++)
				if(rgnames[qi2] == nm){
					s2 := rgsigs[qi2];
					ml := len sig;
					if(len s2 < ml)
						ml = len s2;
					if(sig[0:ml] == s2[0:ml])
						conflict = 1;
				}
			if(conflict != 0)
				return "SyntaxError: invalid regular expression";
			na := array[rgnamesn + 1] of string;
			ns := array[rgnamesn + 1] of string;
			for(qi2 = 0; qi2 < rgnamesn; qi2++){
				na[qi2] = rgnames[qi2];
				ns[qi2] = rgsigs[qi2];
			}
			na[rgnamesn] = nm;
			ns[rgnamesn] = sig;
			rgnames = na;
			rgsigs = ns;
			rgnamesn++;
			nd++;
			if(nd < 128)
				br[nd] = 0;
			pi = nj;
			continue;
		}
		if(pc == '('){
			nd++;
			if(nd < 128)
				br[nd] = 0;
			pi++;
			continue;
		}
		pi++;
	}
	i := 0;
	prev := 0;
	depth := 0;
	ga := array[256] of int;
	while(i < len pat){
		c := int pat[i];
		if(c == '\\'){
			if(i + 1 >= len pat)
				return "SyntaxError: invalid regular expression";
			e := int pat[i+1];
			if(e == 'k' && len pat > i + 1 &&
			   (hasNamed != 0 || uni != 0)){
				if(i + 2 >= len pat || pat[i+2] != '<')
					return "SyntaxError: invalid regular expression";
				(nk, nmk) := rxgname(pat, i + 3, uni);
				if(rxbad != 0 || nk < 0)
					return "SyntaxError: invalid regular expression";
				if(rxnameexists(nmk) == 0)
					return "SyntaxError: invalid regular expression";
				i = nk;
				prev = 1;
				continue;
			}
			j := rxescpat(pat, i, uni, vf, ngroups, 0, 0);
			if(j < 0 || rxbad != 0)
				return "SyntaxError: invalid regular expression";
			if(e == 'b' || e == 'B')
				prev = 0;
			else
				prev = 1;
			i = j;
			continue;
		}
		if(uni != 0 && (c == ']' || c == '}')){
			return "SyntaxError: invalid regular expression";
		}
		if(c == '['){
			j := rxclassscan(pat, i, uni, vf, ngroups, 0);
			if(j < 0 || rxbad != 0)
				return "SyntaxError: invalid regular expression";
			i = j;
			prev = 1;
			continue;
		}
		if(c == '('){
			aflag := 0;
			if(i + 2 < len pat && pat[i+1] == '?' &&
			   pat[i+2] == '<' && i + 3 < len pat &&
			   (pat[i+3] == '=' || pat[i+3] == '!')){
				aflag = 2;
				i += 4;
			}else if(i + 2 < len pat &&
			   pat[i+1] == '?' && pat[i+2] == '<'){
				(nj, nmg) := rxgname(pat, i + 3, uni);
				if(rxbad != 0 || nj < 0)
					return "SyntaxError: invalid regular expression";
				i = nj;
			}else if(i + 2 < len pat &&
			   pat[i+1] == '?' &&
			   (pat[i+2] == '=' || pat[i+2] == '!')){
				if(uni != 0)
					aflag = 1;
				i += 3;
			}else if(i + 2 < len pat &&
			   pat[i+1] == '?' && pat[i+2] == ':'){
				i += 3;
			}else if(i + 1 < len pat && pat[i+1] == '?'){
				vi := i + 2;
				addm := 0;
				delm := 0;
				on := 1;
				total := 0;
				closed := 0;
				while(vi < len pat){
					ch := int pat[vi];
					if(ch == ':'){
						if(total == 0 ||
						   (addm & delm) != 0)
							return "SyntaxError: invalid regular expression";
						closed = 1;
						vi++;
						break;
					}
					if(ch == '-'){
						if(on == 0)
							return "SyntaxError: invalid regular expression";
						on = 0;
						vi++;
						continue;
					}
					bit := 0;
					if(ch == 'i') bit = 2;
					else if(ch == 'm') bit = 4;
					else if(ch == 's') bit = 8;
					else
						return "SyntaxError: invalid regular expression";
					if(on != 0){
						if((addm & bit) != 0)
							return "SyntaxError: invalid regular expression";
						addm = addm | bit;
					}else{
						if((delm & bit) != 0)
							return "SyntaxError: invalid regular expression";
						delm = delm | bit;
					}
					total++;
					vi++;
				}
				if(closed == 0)
					return "SyntaxError: invalid regular expression";
				i = vi;
			}else
				i++;
			depth++;
			if(depth < 256)
				ga[depth] = aflag;
			prev = 0;
			continue;
		}
		if(c == ')'){
			if(depth == 0)
				return "SyntaxError: invalid regular expression";
			if(depth < 256 && ga[depth] != 0 &&
			   (uni != 0 || ga[depth] == 2))
				prev = 0;
			else
				prev = 1;
			depth--;
			i++;
			continue;
		}
		if(c == '|'){
			i++;
			prev = 0;
			continue;
		}
		if(c == '^' || c == '$'){
			i++;
			prev = 0;
			continue;
		}
		if(c == '*' || c == '+' || c == '?'){
			if(prev != 1)
				return "SyntaxError: invalid regular expression";
			i++;
			if(i < len pat && pat[i] == '?')
				i++;
			prev = 2;
			continue;
		}
		if(c == '{'){
			q := rxqlen(pat, i);
			if(q < 0)
				return "SyntaxError: invalid regular expression";
			if(q == 0){
				if(uni != 0)
					return "SyntaxError: invalid regular expression";
				i++;
				prev = 1;
				continue;
			}
			if(prev != 1)
				return "SyntaxError: invalid regular expression";
			i += q;
			if(i < len pat && pat[i] == '?')
				i++;
			prev = 2;
			continue;
		}
		i++;
		prev = 1;
	}
	if(depth != 0)
		return "SyntaxError: invalid regular expression";
	return "";
}

lexbraceenter()
{
	if(lexsn < len lexsa){
		lexsa[lexsn] = lexca;
		lexsg[lexsn] = lexcg;
	}
	lexsn++;
	na := lexca;
	ng := lexcg;
	if(ntok > 0){
		lt := tokget(ntok - 1);
		if(lt.k == TK_PUNC && lt.s == "=>"){
			if(ntok >= 2){
				pt := tokget(ntok - 2);
				if(pt.k == TK_PUNC && pt.s == ")") {
					depth := 1;
					qi := ntok - 3;
					op := -1;
					for(; qi >= 0; qi--){
						qt := tokget(qi);
						if(qt.k == TK_PUNC &&
						   qt.s == ")")
							depth++;
						else if(qt.k == TK_PUNC &&
						   qt.s == "("){
							depth--;
							if(depth == 0){
								op = qi;
								break;
							}
						}
					}
					if(op > 0 &&
					   tokget(op).nl == 0 &&
					   tokget(op-1).k == TK_ID &&
					   tokget(op-1).s == "async")
						na = 1;
				}else if(pt.k == TK_ID && ntok >= 3 &&
				   pt.nl == 0 &&
				   tokget(ntok-3).k == TK_ID &&
				   tokget(ntok-3).s == "async")
					na = 1;
			}
		}else if(lt.k == TK_PUNC && lt.s == ")"){
			depth := 1;
			qi := ntok - 2;
			op := -1;
			for(; qi >= 0; qi--){
				qt := tokget(qi);
				if(qt.k == TK_PUNC && qt.s == ")")
					depth++;
				else if(qt.k == TK_PUNC && qt.s == "("){
					depth--;
					if(depth == 0){
						op = qi;
						break;
					}
				}
			}
			if(op > 0){
				pb := tokget(op - 1);
				ctl := 0;
				if(pb.k == TK_ID &&
				   (pb.s == "if" || pb.s == "for" ||
				    pb.s == "while" || pb.s == "switch" ||
				    pb.s == "catch" || pb.s == "with"))
					ctl = 1;
				if(ctl == 0){
					fi := -1;
					fgen := 0;
					idx := op - 1;
					t0 := tokget(idx);
					if(t0.k == TK_ID &&
					   t0.s != "function"){
						if(idx >= 2 &&
						   tokget(idx-1).k == TK_PUNC &&
						   tokget(idx-1).s == "*" &&
						   tokget(idx-2).k == TK_ID &&
						   tokget(idx-2).s == "function"){
							fi = idx - 2;
							fgen = 1;
						}else if(idx >= 1 &&
						   tokget(idx-1).k == TK_ID &&
						   tokget(idx-1).s == "function")
							fi = idx - 1;
					}else if(t0.k == TK_ID &&
					   t0.s == "function")
						fi = idx;
					else if(t0.k == TK_PUNC &&
					   t0.s == "*" && idx >= 1 &&
					   tokget(idx-1).k == TK_ID &&
					   tokget(idx-1).s == "function"){
						fi = idx - 1;
						fgen = 1;
					}
					if(fi >= 0){
						fasy := 0;
						if(fi > 0 &&
						   tokget(fi).nl == 0 &&
						   tokget(fi-1).k == TK_ID &&
						   tokget(fi-1).s == "async")
							fasy = 1;
						na = fasy;
						ng = fgen;
					}else{
						pstart := op - 1;
						ts := tokget(pstart);
						if(ts.k == TK_PUNC && ts.s == "]"){
							pd := 1;
							qj := pstart - 1;
							for(; qj >= 0; qj--){
								qq := tokget(qj);
								if(qq.k == TK_PUNC &&
								   qq.s == "]")
									pd++;
								else if(qq.k == TK_PUNC &&
								   qq.s == "["){
									pd--;
									if(pd == 0){
										pstart = qj;
										break;
									}
								}
							}
						}
						mang := 0;
						masy := 0;
						mi := pstart - 1;
						if(mi >= 0 &&
						   tokget(mi).k == TK_PUNC &&
						   tokget(mi).s == "*"){
							mang = 1;
							mi--;
						}
						if(mi >= 0 &&
						   tokget(mi).k == TK_ID &&
						   tokget(mi).s == "async" &&
						   tokget(mi+1).nl == 0)
							masy = 1;
						na = masy;
						ng = mang;
					}
				}
			}
		}
	}
	lexca = na;
	lexcg = ng;
}

lexbraceexit()
{
	if(lexsn > 0){
		lexsn--;
		if(lexsn < len lexsa){
			lexca = lexsa[lexsn];
			lexcg = lexsg[lexsn];
		}
	}
}

regexallowed(nl: int): int
{
	if(ntok == 0)
		return 1;
	lt := tokget(ntok - 1);
	if(lt.k == TK_ID){
		if(lt.s == "break" || lt.s == "continue")
			return nl;
		if(lt.s == "yield")
			return lexcg != 0;
		if(lt.s == "await")
			return lexca != 0 || lexmodule != 0;
		if(lt.s == "return" || lt.s == "throw" || lt.s == "case" ||
		   lt.s == "delete" || lt.s == "void" || lt.s == "typeof" ||
		   lt.s == "new" || lt.s == "in" || lt.s == "instanceof" ||
		   lt.s == "else" || lt.s == "do")
			return 1;
		return 0;
	}
	if(lt.k == TK_PUNC){
		if(lt.s == "}")
			return lt.iv;
		if(lt.s == ")" || lt.s == "]" || lt.s == "++" ||
		   lt.s == "--")
			return 0;
		return 1;
	}
	if(lt.k == TK_TMPL)
		return lt.iv;
	return 0;
}

utf8str(u: int): string
{
	b := array[5] of byte;
	k := 0;
	if(u < 0)
		u = 0;
	if(u < 16r80){
		b[0] = byte u;
		k = 1;
	}else if(u < 16r800){
		b[0] = byte (16rC0 | (u >> 6));
		b[1] = byte (16r80 | (u & 16r3F));
		k = 2;
	}else if(u < 16r10000){
		b[0] = byte (16rE0 | (u >> 12));
		b[1] = byte (16r80 | ((u >> 6) & 16r3F));
		b[2] = byte (16r80 | (u & 16r3F));
		k = 3;
	}else{
		b[0] = byte (16rF0 | (u >> 18));
		b[1] = byte (16r80 | ((u >> 12) & 16r3F));
		b[2] = byte (16r80 | ((u >> 6) & 16r3F));
		b[3] = byte (16r80 | (u & 16r3F));
		k = 4;
	}
	return string b[0:k];
}

digitval(c: int, base: int): int
{
	d := -1;
	if(c >= '0' && c <= '9')
		d = c - '0';
	else if(c >= 'a' && c <= 'f')
		d = c - 'a' + 10;
	else if(c >= 'A' && c <= 'F')
		d = c - 'A' + 10;
	if(d < 0 || d >= base)
		return -1;
	return d;
}

scandigits(src: string, n: int, p: int, base: int): (int, int, int)
{
	q := p;
	cnt := 0;
	prev := 0;
	for(;;){
		if(q >= n)
			break;
		c := int src[q];
		if(c == '_'){
			if(prev == 0)
				return (q, cnt, 0);
			if(q + 1 >= n || digitval(int src[q+1], base) < 0)
				return (q, cnt, 0);
			prev = 0;
			q++;
			continue;
		}
		if(digitval(c, base) >= 0){
			cnt++;
			prev = 1;
			q++;
			continue;
		}
		break;
	}
	return (q, cnt, 1);
}

stripus(s: string, a: int, b: int): string
{
	out := "";
	for(i := a; i < b; i++)
		if(s[i] != '_')
			out += s[i:i+1];
	return out;
}

fnbodyisblk(): int
{
	# previous token is ')': decide if this brace opens a function
	# declaration body (statement) or a function expression body
	ip := -1;
	depth := 1;
	qi := ntok - 2;
	while(qi >= 0){
		qt := tokget(qi);
		if(qt.k == TK_PUNC){
			if(qt.s == ")")
				depth++;
			else if(qt.s == "("){
				depth--;
				if(depth == 0){
					ip = qi;
					break;
				}
			}
		}
		qi--;
	}
	if(ip < 0)
		return 1;
	fi := -1;
	ti := ip - 1;
	steps := 0;
	while(ti >= 0 && steps < 4){
		ft := tokget(ti);
		if(ft.k == TK_PUNC && ft.s == "*"){
			ti--;
			steps++;
			continue;
		}
		if(ft.k == TK_ID){
			if(ft.s == "function"){
				fi = ti;
				break;
			}
			ti--;
			steps++;
			continue;
		}
		break;
	}
	if(fi < 0)
		return 1;
	pi := fi - 1;
	if(pi >= 0){
		pt := tokget(pi);
		if(pt.k == TK_ID && pt.s == "async")
			pi--;
	}
	if(pi < 0)
		return 1;
	pt2 := tokget(pi);
	if(pt2.k == TK_PUNC){
		if(pt2.s == ";" || pt2.s == "{" || pt2.s == "}" ||
		   pt2.s == ")")
			return 1;
		return 0;
	}
	if(pt2.k == TK_ID){
		if(pt2.s == "return" || pt2.s == "throw" ||
		   pt2.s == "case" || pt2.s == "delete" ||
		   pt2.s == "void" || pt2.s == "typeof" ||
		   pt2.s == "new" || pt2.s == "in" ||
		   pt2.s == "instanceof" || pt2.s == "yield" ||
		   pt2.s == "await" || pt2.s == "else" ||
		   pt2.s == "do")
			return 0;
	}
	return 1;
}

lex(src: string): string
{
	tokchunks = nil;
	toknch = 0;
	tokstrs = nil;
	toknstr = 0;
	tokstrcap = 0;
	ntok = 0;
	lexca = 0;
	lexcg = 0;
	lexsn = 0;
	lexsa = array[512] of int;
	lexsg = array[512] of int;
	pl := array[] of {
		">>>=", "===", "!==", "**=", "<<=", ">>=", "&&=", "||=", "??=",
		"...", ">>>", "=>", "==", "!=", "<=", ">=", "&&", "||", "??",
		"++", "--", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=",
		"**", "<<", ">>", "?.",
		"{", "}", "(", ")", "[", "]", ";", ",", "<", ">", "+", "-",
		"*", "/", "%", "&", "|", "^", "!", "~", "?", ":", "=", ".", "#",
		"@"
	};
	punctab = pl;
	tmplBr = nil;
	ntmpl = 0;
	srcs = src;
	i := 0;
	nl := 0;
	bol := 1;
	n := len src;
	bt := array[256] of int;
	nbt := 0;
	if(n >= 2 && src[0] == '#' && src[1] == '!'){
		while(i < n && src[i] != '\n' && src[i] != '\r' &&
		      src[i] != 16r2028 && src[i] != 16r2029)
			i++;
	}
	while(i < n){
		c := src[i];
		# Unicode whitespace (src is indexed by code point here)
		if(c == 16rA0 || c == 16rFEFF || c == 16r1680 ||
		   (c >= 16r2000 && c <= 16r200A) || c == 16r202F ||
		   c == 16r205F || c == 16r3000){
			i++;
			continue;
		}
		if(c == 16r2028 || c == 16r2029){
			nl = 1;
			bol = 1;
			i++;
			continue;
		}
		if(c == '\n' || c == '\r'){
			nl = 1;
			bol = 1;
			i++;
			continue;
		}
		if(c == ' ' || c == '\t' || c == '\f' || c == 11){
			i++;
			continue;
		}
		# Annex B HTML-like comments: <!-- anywhere, --> at line start
		if(lexmodule == 0 && c == '<' && haspre(i, "<!--")){
			while(i < n && src[i] != '\n' && src[i] != '\r' &&
			      src[i] != 16r2028 && src[i] != 16r2029)
				i++;
			continue;
		}
		if(lexmodule == 0 && c == '-' && bol != 0 &&
		   haspre(i, "-->")){
			while(i < n && src[i] != '\n' && src[i] != '\r' &&
			      src[i] != 16r2028 && src[i] != 16r2029)
				i++;
			continue;
		}
		if(c == '/' && haspre(i, "//")){
			while(i < n && src[i] != '\n' && src[i] != '\r' &&
			      src[i] != 16r2028 && src[i] != 16r2029)
				i++;
			continue;
		}
		if(c == '/' && haspre(i, "/*")){
			i += 2;
			foundc := 0;
			hadnl := 0;
			while(i + 1 < n){
				if(src[i] == '*' && src[i+1] == '/'){
					i += 2;
					foundc = 1;
					break;
				}
				if(src[i] == '\n' || src[i] == '\r' ||
				   src[i] == 16r2028 ||
				   src[i] == 16r2029){
					nl = 1;
					hadnl = 1;
				}
				i++;
			}
			if(foundc == 0)
				return "SyntaxError: unterminated comment";
			if(hadnl != 0)
				bol = 1;
			continue;
		}
		bol = 0;
		lexp0 = i;
		if((c == '{' || c == '}') &&
		   !(c == '}' && ntmpl > 0 && tmplBr[ntmpl-1] == 0)){
			lexp1 = i + 1;
			piv := 0;
			if(c == '{'){
				blk := 0;
				if(ntok == 0)
					blk = 1;
				else{
					lt := tokget(ntok-1);
					if(lt.k == TK_PUNC && lt.s == ")")
						blk = fnbodyisblk();
					else if(lt.k == TK_PUNC &&
					   (lt.s == ";" || lt.s == "}" ||
					    lt.s == "{"))
						blk = 1;
					else if(lt.k == TK_ID &&
					   (lt.s == "else" ||
					    lt.s == "do" ||
					    lt.s == "try" ||
					    lt.s == "finally"))
						blk = 1;
					else if(lt.k == TK_ID &&
					   ntok >= 2 &&
					   tokstr(ntok-2) == "class")
						blk = 1;
				}
				if(nbt < 256)
					bt[nbt++] = blk;
				piv = blk;
				lexbraceenter();
				puttokp(33, piv, nl);
			}else{
				if(nbt > 0){
					nbt--;
					piv = bt[nbt];
				}
				lexbraceexit();
				puttokp(34, piv, nl);
			}
			if(ntmpl > 0){
				if(c == '{')
					tmplBr[ntmpl-1] =
						tmplBr[ntmpl-1] + 1;
				else
					tmplBr[ntmpl-1] =
						tmplBr[ntmpl-1] - 1;
			}
			i++;
			nl = 0;
			continue;
		}
		if(c == '/' && regexallowed(nl) != 0){
			i++;
			body := "";
			seg := i;
			incls := 0;
			ok := 0;
			while(i < n){
				ch := src[i];
				if(ch == '\n' || ch == '\r' ||
				   ch == 16r2028 || ch == 16r2029)
					return "SyntaxError: unterminated regexp";
				if(ch == '\\' && i + 1 < n){
					nc := src[i+1];
					if(nc == '\n' || nc == '\r' ||
					   nc == 16r2028 || nc == 16r2029)
						return "SyntaxError: unterminated regexp";
					body += src[seg:i+2];
					i += 2;
					seg = i;
					continue;
				}
				if(ch == '[')
					incls = 1;
				else if(ch == ']')
					incls = 0;
				if(ch == '/' && incls == 0){
					body += src[seg:i];
					i++;
					ok = 1;
					break;
				}
				i++;
			}
			if(ok == 0)
				return "SyntaxError: unterminated regexp";
			fl := 0;
			while(i < n && isalnum(src[i])){
				fc := src[i];
				bit := 0;
				if(fc == 'g') bit = 1;
				else if(fc == 'i') bit = 2;
				else if(fc == 'm') bit = 4;
				else if(fc == 's') bit = 8;
				else if(fc == 'u') bit = 16;
				else if(fc == 'y') bit = 32;
				else if(fc == 'd') bit = 64;
				else if(fc == 'v') bit = 256;
				else return "SyntaxError: invalid regexp flags";
				if((fl & bit) != 0 ||
				   (bit == 16 && (fl & 256) != 0) ||
				   (bit == 256 && (fl & 16) != 0))
					return "SyntaxError: duplicate regexp flag";
				fl = fl | bit;
				i++;
			}
			rxe := rxvalidate(body, fl);
			if(rxe != "")
				return rxe;
			lexp1 = i;
			puttok(TK_REG, body, fl, 0.0, nl);
			nl = 0;
			continue;
		}
		if(isalpha(c) || (c == '\\' && i + 1 < n && src[i+1] == 'u')){
			st := i;
			name := "";
			hadEsc := 0;
			for(; i < n; ){
				if(isalnum(src[i])){
					name += src[i:i+1];
					i++;
					continue;
				}
				if(src[i] == '\\' && i + 1 < n &&
				   src[i+1] == 'u'){
					hadEsc = 1;
					j := i + 2;
					h := 0;
					ok := 0;
					if(j < n && src[j] == '{'){
						j++;
						k := 0;
						while(j < n && src[j] != '}'){
							hv := hexval(src[j]);
							if(hv < 0)
								break;
							h = h * 16 + hv;
							j++;
							k++;
						}
						if(k > 0 && j < n &&
						   src[j] == '}'){
							j++;
							ok = 1;
						}
					}else{
						ok = 1;
						for(k := 0; k < 4; k++){
							hv := -1;
							if(j + k < n)
								hv = hexval(src[j+k]);
							if(hv < 0){
								ok = 0;
								break;
							}
							h = h * 16 + hv;
						}
						j += 4;
					}
					if(ok == 0 || h > 16r10FFFF)
						return "SyntaxError: invalid Unicode escape sequence";
					if(name == ""){
						if(isalpha(h) == 0)
							return "SyntaxError: invalid identifier";
					}else if(isalnum(h) == 0)
						return "SyntaxError: invalid identifier";
					name += utf8str(h);
					i = j;
					continue;
				}
				break;
			}
			if(name == "")
				return "SyntaxError: invalid identifier";
			lexp1 = i;
			puttok(TK_ID, name, 0, 0.0, nl);
			tokescset(ntok-1, hadEsc);
			nl = 0;
			continue;
		}
		if(isdigit(c) || (c == '.' && i + 1 < n && isdigit(src[i+1]))){
			st := i;
			sawdot := 0;
			sawexp := 0;
			islegacy := 0;
			radix := 10;
			if(c == '.'){
				sawdot = 1;
				i++;
				(ni, nc, ok) := scandigits(src, n, i, 10);
				if(ok == 0 || nc == 0)
					return "SyntaxError: invalid number";
				i = ni;
				if(i < n && (src[i] == 'e' || src[i] == 'E')){
					sawexp = 1;
					i++;
					if(i < n && (src[i] == '+' || src[i] == '-'))
						i++;
					(ni2, nc2, ok2) := scandigits(src, n, i, 10);
					if(ok2 == 0 || nc2 == 0)
						return "SyntaxError: invalid number";
					i = ni2;
				}
			}else if(c == '0' && i + 1 < n &&
			   (src[i+1] == 'x' || src[i+1] == 'X')){
				radix = 16;
				i += 2;
				(ni3, nc3, ok3) := scandigits(src, n, i, 16);
				if(ok3 == 0 || nc3 == 0)
					return "SyntaxError: invalid number";
				i = ni3;
			}else if(c == '0' && i + 1 < n &&
			   (src[i+1] == 'b' || src[i+1] == 'B')){
				radix = 2;
				i += 2;
				(ni4, nc4, ok4) := scandigits(src, n, i, 2);
				if(ok4 == 0 || nc4 == 0)
					return "SyntaxError: invalid number";
				i = ni4;
			}else if(c == '0' && i + 1 < n &&
			   (src[i+1] == 'o' || src[i+1] == 'O')){
				radix = 8;
				i += 2;
				(ni5, nc5, ok5) := scandigits(src, n, i, 8);
				if(ok5 == 0 || nc5 == 0)
					return "SyntaxError: invalid number";
				i = ni5;
			}else{
				if(c == '0' && i + 1 < n &&
				   src[i+1] == '_')
					return "SyntaxError: invalid number";
				if(c == '0' && i + 1 < n &&
				   isdigit(src[i+1])){
					islegacy = 1;
					i++;
					while(i < n && isdigit(src[i]))
						i++;
				}else{
					(ni6, nc6, ok6) := scandigits(src,
						n, i, 10);
					if(ok6 == 0 || nc6 == 0)
						return "SyntaxError: invalid number";
					i = ni6;
				}
				if(i < n && src[i] == '.'){
					sawdot = 1;
					i++;
					(ni7, nc7, ok7) := scandigits(src,
						n, i, 10);
					if(ok7 == 0)
						return "SyntaxError: invalid number";
					i = ni7;
				}
				if(i < n && (src[i] == 'e' || src[i] == 'E')){
					sawexp = 1;
					i++;
					if(i < n && (src[i] == '+' || src[i] == '-'))
						i++;
					(ni8, nc8, ok8) := scandigits(src,
						n, i, 10);
					if(ok8 == 0 || nc8 == 0)
						return "SyntaxError: invalid number";
					i = ni8;
				}
			}
			if(i < n && src[i] == 'n'){
				if(sawdot != 0 || sawexp != 0 ||
				   islegacy != 0)
					return "SyntaxError: invalid number";
				txt := stripus(src, st, i);
				i++;
				if(i < n && (isalnum(src[i]) ||
				   src[i] == '_' || src[i] == '$' ||
				   src[i] == '\\'))
					return "SyntaxError: invalid number";
				lexp1 = i;
				puttok(TK_BIG, txt, 0, 0.0, nl);
				nl = 0;
				continue;
			}
			if(i < n && (isalnum(src[i]) ||
			   src[i] == '_' || src[i] == '$' ||
			   src[i] == '\\'))
				return "SyntaxError: invalid number";
			txt2 := stripus(src, st, i);
			ishex := 0;
			if(radix == 16)
				ishex = 1;
			(iv, rv) := numvaltxt(txt2, ishex);
			lexp1 = i;
			puttok(TK_NUM, txt2, iv, rv, nl);
			nl = 0;
			continue;
		}
		if(c == '"' || c == '\''){
			q := c;
			i++;
			out := "";
			octf := 0;
			badsur := 0;
			hadbs := 0;
			while(i < n && src[i] != q){
				ch := src[i];
				if(ch == '\n' || ch == '\r')
					return "SyntaxError: unterminated string literal";
				if(ch == '\\' && i + 1 < n){
					hadbs = 1;
					i++;
					e := src[i];
					if(e == 'n') out += "\n";
					else if(e == 't') out += "\t";
					else if(e == 'r') out += "\r";
					else if(e == 'b') out += "\b";
					else if(e == 'f') out += "\f";
					else if(e == 'v') out += "\v";
					else if(e == '0'){
						oc := 0;
						oj := i + 1;
						okc := 1;
						while(okc < 3 && oj < n &&
						   src[oj] >= '0' &&
						   src[oj] <= '7'){
							oc = oc * 8 +
								int src[oj] - '0';
							oj++;
							okc++;
						}
						if(oj > i + 1 || (i + 1 < n &&
						   src[i+1] >= '8' &&
						   src[i+1] <= '9'))
							octf = 1;
						out += utf8str(oc);
						if(oj > i + 1)
							i = oj - 1;
					}
					else if(e >= '1' && e <= '7'){
						octf = 1;
						ov1 := int e - '0';
						oj := i + 1;
						ok1 := 1;
						olim := 3;
						if(e > '3')
							olim = 2;
						while(ok1 < olim && oj < n &&
						   src[oj] >= '0' &&
						   src[oj] <= '7'){
							ov1 = ov1 * 8 +
								int src[oj] - '0';
							oj++;
							ok1++;
						}
						out += utf8str(ov1);
						i = oj - 1;
					}
					else if(e == '8' || e == '9'){
						octf = 1;
						out += src[i:i+1];
					}
					else if(e == '\n') { }
					else if(e == '\r'){
						if(i + 1 < n && src[i+1] == '\n')
							i++;
					}else if(e == 16r2028 || e == 16r2029)
						;
					else if(e == 'x'){
						h1 := -1; h2 := -1;
						if(i + 2 < n){ h1 = hexval(src[i+1]); h2 = hexval(src[i+2]); }
						if(h1 < 0 || h2 < 0)
							return "SyntaxError: invalid hexadecimal escape sequence";
						out += utf8str(h1 * 16 + h2);
						i += 2;
					}else if(e == 'u'){
						h := 0; k := 1; ok := 0;
						if(i + 1 < n && src[i+1] == '{'){
							k = 2;
							while(i + k < n && src[i+k] != '}'){
								hv := hexval(src[i+k]);
								if(hv < 0) break;
								if(h > (16r10FFFF - hv) / 16)
									return "SyntaxError: invalid Unicode escape sequence";
								h = h * 16 + hv;
								k++;
								ok = 1;
							}
							if(!ok || i + k >= n ||
							   src[i+k] != '}')
								return "SyntaxError: invalid Unicode escape sequence";
							if(h >= 16rD800 && h <= 16rDFFF)
								badsur = 1;
							out += utf8str(h);
							i += k;
						}else{
							ok = 1;
							for(j := 0; j < 4; j++){
								hv := -1;
								if(i + 1 + j < n) hv = hexval(src[i+1+j]);
								if(hv < 0){ ok = 0; break; }
								h = h * 16 + hv;
							}
							if(!ok)
								return "SyntaxError: invalid Unicode escape sequence";
							ubase := i;
							if(h >= 16rD800 && h <= 16rDBFF &&
							   ubase + 11 < n &&
							   src[ubase+5] == '\\' &&
							   src[ubase+6] == 'u'){
								lo := 0;
								okl := 1;
								for(j2 := 0; j2 < 4; j2++){
									hv2 := hexval(src[ubase+7+j2]);
									if(hv2 < 0){
										okl = 0;
										break;
									}
									lo = lo * 16 + hv2;
								}
								if(okl != 0 &&
								   lo >= 16rDC00 &&
								   lo <= 16rDFFF){
									h = 16r10000 +
									    ((h - 16rD800) << 10) +
									    (lo - 16rDC00);
									i = ubase + 10;
								}else{
									badsur = 1;
									i = ubase + 4;
								}
							}else if(h >= 16rD800 &&
							   h <= 16rDFFF){
								badsur = 1;
								i = ubase + 4;
							}else
								i = ubase + 4;
							out += utf8str(h);
						}
					}else
						out += src[i:i+1];
					i++;
					continue;
				}
				out += src[i:i+1];
				i++;
			}
			if(i >= n)
				return "SyntaxError: unterminated string literal";
			i++;
			lexp1 = i;
			puttok(TK_STR, out,
				octf | (badsur << 2) | (hadbs << 3),
				0.0, nl);
			nl = 0;
			continue;
		}
		if(c == '`'){
			(tout, traw, tknd, tni, terr) :=
				scantmpl(src, i + 1);
			if(terr != "")
				return terr;
			i = tni;
			lexp1 = i;
			puttok(TK_TMPL, tout, tknd, 0.0, nl);
			tokrawset(ntok - 1, traw);
			nl = 0;
			if((tknd & 1) != 0)
				pushtmpl();
			continue;
		}
		if(c == '}' && ntmpl > 0 && tmplBr[ntmpl-1] == 0){
			i++;
			ntmpl--;
			(tout, traw, tknd, tni, terr) :=
				scantmpl(src, i);
			if(terr != "")
				return terr;
			i = tni;
			lexp1 = i;
			puttok(TK_TMPL, tout, 2 + tknd, 0.0, nl);
			tokrawset(ntok - 1, traw);
			nl = 0;
			if((tknd & 1) != 0)
				pushtmpl();
			continue;
		}
		# punctuators, longest first
		got := 0;
		for(pi := 0; pi < len pl; pi++){
			if(pl[pi] == "?." && i + 2 < n &&
			   isdigit(src[i+2]))
				continue;
			if(haspre(i, pl[pi])){
				piv := 0;
				if(pl[pi] == "{"){
					blk := 0;
					if(ntok == 0)
						blk = 1;
					else{
						lt := tokget(ntok-1);
						if(lt.k == TK_PUNC &&
						   (lt.s == ")" || lt.s == ";" ||
						    lt.s == "}" || lt.s == "{"))
							blk = 1;
						else if(lt.k == TK_ID &&
						   (lt.s == "else" ||
						    lt.s == "do" ||
						    lt.s == "try" ||
						    lt.s == "finally"))
							blk = 1;
						else if(lt.k == TK_ID &&
						   ntok >= 2 &&
						   tokstr(ntok-2) == "class")
							blk = 1;
					}
					if(nbt < 256)
						bt[nbt++] = blk;
					piv = blk;
					lexbraceenter();
				}else if(pl[pi] == "}"){
					if(nbt > 0){
						nbt--;
						piv = bt[nbt];
					}
					lexbraceexit();
				}
				lexp1 = i + len pl[pi];
				puttokp(pi, piv, nl);
				if(ntmpl > 0){
					if(pl[pi] == "{")
						tmplBr[ntmpl-1] =
							tmplBr[ntmpl-1] + 1;
					else if(pl[pi] == "}")
						tmplBr[ntmpl-1] =
							tmplBr[ntmpl-1] - 1;
				}
				i += len pl[pi];
				got = 1;
				break;
			}
		}
		if(got != 0){
			nl = 0;
			continue;
		}
		return sys->sprint("unexpected character %d at %d", c, i);
	}
	lexp0 = i;
	lexp1 = i;
	puttok(TK_EOF, "", 0, 0.0, nl);
	return "";
}

numvaltxt(txt: string, ishex: int): (int, real)
{
	if(mt == nil)
		mt = load Math Math->PATH;
	n := len txt;
	i := 0;
	if(ishex || (n > 1 && txt[0] == '0' &&
	   (txt[1] == 'b' || txt[1] == 'B' ||
	    txt[1] == 'o' || txt[1] == 'O'))){
		base := 16;
		if(!ishex){
			if(txt[1] == 'b' || txt[1] == 'B')
				base = 2;
			else
				base = 8;
		}
		rv := 0.0;
		for(i = 2; i < n; i++){
			h := digitval(int txt[i], base);
			if(h < 0)
				break;
			rv = rv * real base + real h;
		}
		iv := 0;
		if(rv >= -2147483648.0 && rv <= 2147483647.0){
			ii := int rv;
			if(real ii == rv)
				iv = ii;
		}
		return (iv, rv);
	}
	# legacy octal literal in non-strict code
	if(n > 1 && txt[0] == '0' && isdigit(txt[1])){
		alloct := 1;
		for(j := 1; j < n; j++){
			if(txt[j] < '0' || txt[j] > '7')
				alloct = 0;
		}
		if(alloct != 0){
			rv2 := 0.0;
			for(j2 := 0; j2 < n; j2++)
				rv2 = rv2 * 8.0 +
					real (int txt[j2] - '0');
			iv2 := 0;
			if(rv2 <= 2147483647.0){
				ii2 := int rv2;
				if(real ii2 == rv2)
					iv2 = ii2;
			}
			return (iv2, rv2);
		}
	}
	rv := real txt;
	if(rv < 0.0)
		rv = 0.0;
	iv := 0;
	if(rv == rv && rv >= -2147483648.0 &&
	   rv <= 2147483647.0){
		ii := int rv;
		if(real ii == rv)
			iv = ii;
	}
	return (iv, rv);
}

numkey(t: Tok): string
{
	s := t.s;
	if(len s >= 2 && s[0] == '0'){
		c := s[1];
		if(c == 'x' || c == 'X' || c == 'b' || c == 'B' ||
		   c == 'o' || c == 'O'){
			bv := big 0;
			base := 10;
			if(c == 'x' || c == 'X')
				base = 16;
			else if(c == 'b' || c == 'B')
				base = 2;
			else
				base = 8;
			for(i := 2; i < len s; i++){
				h := hexval(s[i]);
				if(h < 0 || h >= base)
					break;
				bv = bv * big base + big h;
			}
			return sys->sprint("%bd", bv);
		}
	}
	rv := t.rv;
	if(rv > 1.0e308)
		return "Infinity";
	if(rv < -1.0e308)
		return "-Infinity";
	bv := big rv;
	if(real bv == rv && rv < 1.0e21 && rv >= -1.0e21)
		return sys->sprint("%bd", bv);
	neg := 0;
	m := rv;
	if(m < 0.0){
		neg = 1;
		m = -m;
	}
	if(m != 0.0 && (m < 1.0e-6 || m >= 1.0e21)){
		ex := 0;
		while(m >= 10.0){
			m = m / 10.0;
			ex++;
		}
		while(m < 1.0){
			m = m * 10.0;
			ex--;
		}
		ms := sys->sprint("%g", m);
		es := sys->sprint("%d", ex);
		if(ex >= 0)
			es = "+" + es;
		if(neg != 0)
			return "-" + ms + "e" + es;
		return ms + "e" + es;
	}
	if(len s > 0 && s[0] == '.')
		return "0" + s;
	return s;
}

bigkey(t: Tok): string
{
	s := t.s;
	if(len s >= 2 && s[0] == '0'){
		c := s[1];
		if(c == 'x' || c == 'X' || c == 'b' || c == 'B' ||
		   c == 'o' || c == 'O'){
			bv := big 0;
			base := 10;
			if(c == 'x' || c == 'X')
				base = 16;
			else if(c == 'b' || c == 'B')
				base = 2;
			else
				base = 8;
			for(i := 2; i < len s; i++){
				h := hexval(s[i]);
				if(h < 0 || h >= base)
					break;
				bv = bv * big base + big h;
			}
			return sys->sprint("%bd", bv);
		}
	}
	return s;
}

# ---------------- parser ----------------

cur(): Tok
{
	if(tp >= ntok || tp < 0)
		return tokget(ntok - 1);
	return tokget(tp);
}

tokis(k: int, s: string): int
{
	if(tp < 0)
		return 0;
	if(tp >= ntok) return 0;
	t := tokget(tp);
	return t.k == k && t.s == s;
}

punc(s: string): int
{
	return tokis(TK_PUNC, s);
}

ideq(s: string): int
{
	if(tp < 0 || tp >= ntok)
		return 0;
	t := tokget(tp);
	return t.k == TK_ID && t.s == s && t.esc == 0;
}

tokid(i: int, s: string): int
{
	if(i < 0 || i >= ntok || tokkind(i) != TK_ID)
		return 0;
	return tokstr(i) == s && tokescget(i) == 0;
}

adv(): ref Tok
{
	tt := tokget(tp);
	t := ref tt;
	if(tp < ntok - 1)
		tp++;
	return t;
}

eatp(s: string): int
{
	if(punc(s)){
		tp++;
		return 1;
	}
	return 0;
}

expectp(s: string)
{
	if(!eatp(s))
		perr = "expected '" + s + "'";
}

kwd(s: string): int
{
	if(s == "break" || s == "case" || s == "catch" || s == "class")
		return 1;
	if(s == "const" || s == "continue" || s == "debugger" ||
	   s == "default" || s == "delete" || s == "do" || s == "else")
		return 1;
	if(s == "enum" || s == "export" || s == "extends" || s == "false" ||
	   s == "finally" || s == "for" || s == "function")
		return 1;
	if(s == "if" || s == "import" || s == "in" || s == "instanceof" ||
	   s == "new" || s == "null" || s == "return")
		return 1;
	if(s == "super" || s == "switch" || s == "this" || s == "throw" ||
	   s == "true" || s == "try" || s == "typeof")
		return 1;
	if(s == "var" || s == "void" || s == "while" || s == "with")
		return 1;
	if(s == "yield")
		return genparse;
	return 0;
}

expectid(): string
{
	t := cur();
	if(t.k != TK_ID){
		perr = "expected identifier";
		return "";
	}
	tp++;
	return t.s;
}

privname(): string
{
	if(tp <= 0 || tokp0get(tp) != tokp1get(tp-1)){
		perr = "SyntaxError: whitespace after '#'";
		return "";
	}
	return expectid();
}

semi()
{
	if(eatp(";"))
		return;
	if(tp < ntok){
		t := tokget(tp);
		if(t.k == TK_EOF || t.s == "}" || t.nl != 0)
			return;
	}
	perr = "expected ';'";
}

parseProgram(): ref Node
{
	n := mknode(NK_PROGRAM);
	n.kids = nil;
	n.n = 0;
	single_stmt = 0;
	usingok = 0;
	while(tp < ntok && tokkind(tp) != TK_EOF){
		if(tp + 1 < ntok &&
		   tokkind(tp) == TK_PUNC && tokstr(tp) == "{" &&
		   tokkind(tp+1) == TK_PUNC && tokstr(tp+1) == "}"){
			tp += 2;
			continue;
		}
		s := parseStatement();
		if(perr != "") return n;
		if(s != nil)
			nodeadd(n, s);
	}
	return n;
}

# ---------------- module items ----------------

parseModuleProgram(): ref Node
{
	n := mknode(NK_PROGRAM);
	n.kids = nil;
	n.n = 0;
	single_stmt = 0;
	usingok = 1;
	while(tp < ntok && tokkind(tp) != TK_EOF){
		s: ref Node;
		if(ideq("import") && !(tp + 1 < ntok &&
		   tokkind(tp+1) == TK_PUNC &&
		   (tokstr(tp+1) == "(" || tokstr(tp+1) == ".")))
			s = parseImportDecl();
		else if(ideq("export"))
			s = parseExportDecl();
		else
			s = parseStatement();
		if(perr != "")
			return n;
		if(s != nil)
			nodeadd(n, s);
	}
	return n;
}

parseModuleName(): string
{
	t := cur();
	if(t.k != TK_ID && t.k != TK_STR){
		perr = "SyntaxError: expected module export name";
		return "";
	}
	if(t.k == TK_STR && (t.iv & 4) != 0){
		perr = "SyntaxError: unpaired surrogate in module export name";
		return "";
	}
	tp++;
	return t.s;
}

checkModuleBindingName(name: string)
{
	if(name == "")
		return;
	if(kwd(name) != 0 || badstrictname(name) != 0 ||
	   name == "await")
		perr = "SyntaxError: reserved word as identifier";
}

parseImportAttrs(): ref Node
{
	if(!ideq("with"))
		return nil;
	tp++;
	if(!punc("{")){
		perr = "SyntaxError: expected '{'";
		return nil;
	}
	a := mknode(NK_OBJECT);
	a.kids = nil;
	a.n = 0;
	expectp("{");
	while(perr == "" && tp < ntok && !punc("}")){
		key := "";
		t := cur();
		if(t.k == TK_ID || t.k == TK_STR){
			key = t.s;
			tp++;
		}else{
			perr = "SyntaxError: expected import attribute key";
			break;
		}
		expectp(":");
		if(cur().k != TK_STR){
			perr = "SyntaxError: import attribute value must be a string";
			break;
		}
		val := mkstrn(cur().s);
		tp++;
		pr := mknode(NK_PROP);
		pr.s = key;
		pr.a = val;
		nodeadd(a, pr);
		if(!eatp(","))
			break;
	}
	expectp("}");
	return a;
}

parseImportDecl(): ref Node
{
	tp++;	# import
	n := mknode(NK_IMPORT);
	n.iv = 0;
	n.kids = nil;
	n.n = 0;
	if(cur().k == TK_STR){
		n.s = cur().s;
		tp++;
		n.a = parseImportAttrs();
		semi();
		return n;
	}
	if(ideq("defer") && tp + 1 < ntok &&
	   tokkind(tp+1) == TK_PUNC && tokstr(tp+1) == "*"){
		n.iv = n.iv | 2;
		tp++;
	}else if(ideq("source") && tp + 2 < ntok &&
	   tokkind(tp+1) == TK_ID && tokid(tp+2, "from")){
		n.iv = n.iv | 4;
		tp++;
	}
	if((n.iv & 2) != 0){
		if(!punc("*")){
			perr = "SyntaxError: expected '*'";
			return n;
		}
		tp++;
		if(!ideq("as")){
			perr = "SyntaxError: expected 'as'";
			return n;
		}
		tp++;
		local := expectid();
		checkModuleBindingName(local);
		imp := mknode(NK_IMP);
		imp.s = local;
		imp.s2 = "*";
		imp.iv = 2;
		nodeadd(n, imp);
	}else if((n.iv & 4) != 0){
		local2 := expectid();
		checkModuleBindingName(local2);
		imp2 := mknode(NK_IMP);
		imp2.s = local2;
		imp2.s2 = "default";
		imp2.iv = 1;
		nodeadd(n, imp2);
	}else if(cur().k == TK_ID){
		local3 := expectid();
		checkModuleBindingName(local3);
		imp3 := mknode(NK_IMP);
		imp3.s = local3;
		imp3.s2 = "default";
		imp3.iv = 1;
		nodeadd(n, imp3);
		if(eatp(",")){
			if(punc("*")){
				tp++;
				if(!ideq("as")){
					perr = "SyntaxError: expected 'as'";
					return n;
				}
				tp++;
				local4 := expectid();
				checkModuleBindingName(local4);
				imp4 := mknode(NK_IMP);
				imp4.s = local4;
				imp4.s2 = "*";
				imp4.iv = 2;
				nodeadd(n, imp4);
			}else if(punc("{")){
				parseNamedImports(n);
			}else{
				perr = "SyntaxError: expected import binding";
				return n;
			}
		}
	}else if(punc("*")){
		tp++;
		if(!ideq("as")){
			perr = "SyntaxError: expected 'as'";
			return n;
		}
		tp++;
		local5 := expectid();
		checkModuleBindingName(local5);
		imp5 := mknode(NK_IMP);
		imp5.s = local5;
		imp5.s2 = "*";
		imp5.iv = 2;
		nodeadd(n, imp5);
	}else if(punc("{")){
		parseNamedImports(n);
	}else{
		perr = "SyntaxError: expected import binding";
		return n;
	}
	if(perr != "")
		return n;
	if(!ideq("from")){
		perr = "SyntaxError: expected 'from'";
		return n;
	}
	tp++;
	if(cur().k != TK_STR){
		perr = "SyntaxError: expected module specifier";
		return n;
	}
	n.s = cur().s;
	tp++;
	n.a = parseImportAttrs();
	semi();
	return n;
}

parseNamedImports(n: ref Node)
{
	expectp("{");
	while(perr == "" && tp < ntok && !punc("}")){
		wasstr := cur().k == TK_STR;
		imported := parseModuleName();
		if(perr != "")
			break;
		local := imported;
		if(ideq("as")){
			tp++;
			if(cur().k != TK_ID){
				perr = "SyntaxError: expected identifier";
				break;
			}
			local = cur().s;
			tp++;
		}else if(wasstr){
			perr = "SyntaxError: string import name requires 'as'";
			break;
		}
		checkModuleBindingName(local);
		imp := mknode(NK_IMP);
		imp.s = local;
		imp.s2 = imported;
		imp.iv = 0;
		nodeadd(n, imp);
		if(!eatp(","))
			break;
	}
	expectp("}");
}

parseExportDecl(): ref Node
{
	tp++;	# export
	n := mknode(NK_EXPORT);
	n.kids = nil;
	n.n = 0;
	if(ideq("default")){
		tp++;
		n.iv = 5;
		if(punc("@")){
			parseDecorators();
			if(!ideq("class"))
				perr = "SyntaxError: class expected after decorator";
		}
		if(ideq("class")){
			n.a = parseClass();
			return n;
		}
		if(ideq("function")){
			n.a = parseFunctionDecl(0, 1);
			return n;
		}
		if(ideq("async") && tp + 1 < ntok &&
		   tokid(tp+1, "function") && toknlget(tp+1) == 0){
			tp++;
			n.a = parseFunctionDecl(1, 1);
			return n;
		}
		n.a = parseAssign();
		semi();
		return n;
	}
	if(punc("*")){
		tp++;
		if(ideq("as")){
			tp++;
			n.s2 = parseModuleName();
			n.iv = 4;
		}else
			n.iv = 3;
		if(!ideq("from")){
			perr = "SyntaxError: expected 'from'";
			return n;
		}
		tp++;
		if(cur().k != TK_STR){
			perr = "SyntaxError: expected module specifier";
			return n;
		}
		n.s = cur().s;
		tp++;
		n.a = parseImportAttrs();
		semi();
		return n;
	}
	if(punc("{")){
		tp++;
		while(perr == "" && tp < ntok && !punc("}")){
			wasstr := cur().k == TK_STR;
			local := parseModuleName();
			if(perr != "")
				break;
			exported := local;
			if(ideq("as")){
				tp++;
				exported = parseModuleName();
			}
			sp := mknode(NK_EXPORTSPEC);
			sp.s = local;
			sp.s2 = exported;
			if(wasstr)
				sp.iv = 1;
			nodeadd(n, sp);
			if(!eatp(","))
				break;
		}
		expectp("}");
		if(ideq("from")){
			tp++;
			n.iv = 2;
			if(cur().k != TK_STR){
				perr = "SyntaxError: expected module specifier";
				return n;
			}
			n.s = cur().s;
			tp++;
			n.a = parseImportAttrs();
		}else{
			n.iv = 1;
			for(si := 0; si < n.n; si++)
				if(n.kids[si] != nil &&
				   (n.kids[si].iv & 1) != 0)
					perr = "SyntaxError: string local export name";
		}
		semi();
		return n;
	}
	n.iv = 0;
	if(ideq("var") || ideq("const") ||
	   (ideq("let") && tp + 1 < ntok)){
		n.a = parseVar(cur().s);
		return n;
	}
	if(ideq("function")){
		n.a = parseFunctionDecl(0, 0);
		return n;
	}
	if(ideq("async") && tp + 1 < ntok &&
	   tokid(tp+1, "function") && toknlget(tp+1) == 0){
		tp++;
		n.a = parseFunctionDecl(1, 0);
		return n;
	}
	if(ideq("class")){
		cn := parseClass();
		if(cn.s == "")
			perr = "SyntaxError: class declaration requires a name";
		d := mknode(NK_CLASSDECL);
		d.s = cn.s;
		d.a = cn;
		n.a = d;
		return n;
	}
	perr = "SyntaxError: expected export declaration";
	return n;
}

parseUsing(kind: int): ref Node
{
	if(single_stmt != 0)
		perr = "SyntaxError: using declaration in statement position";
	tp++;
	n := mknode(NK_VAR);
	n.s = "const";
	n.usingk = kind;
	n.kids = nil;
	n.n = 0;
	for(;;){
		if(cur().k != TK_ID){
			perr = "SyntaxError: expected identifier";
			return n;
		}
		name := cur().s;
		if(kwd(name) != 0 ||
		   (name == "await" &&
		    (asyncparse > 0 || staticdepth > 0 || moduleparse > 0)) ||
		   name == "using"){
			perr = "SyntaxError: reserved word as identifier";
			return n;
		}
		tp++;
		if(!eatp("=")){
			perr = "SyntaxError: missing initializer";
			return n;
		}
		d := mknode(NK_DECL);
		d.s = name;
		d.a = mkid(name);
		d.b = parseAssign();
		n.kids = listadd(n.kids, n.n, d);
		n.n++;
		if(!eatp(","))
			break;
	}
	semi();
	return n;
}

parseBlock(): ref Node
{
	sv := noin;
	olduse := usingok;
	oldss := single_stmt;
	noin = 0;
	usingok = 1;
	single_stmt = 0;
	n := mknode(NK_BLOCK);
	expectp("{");
	while(perr == "" && tp < ntok && !punc("}")){
		if(cur().k == TK_EOF)
			break;
		if(tp + 1 < ntok &&
		   tokkind(tp) == TK_PUNC && tokstr(tp) == "{" &&
		   tokkind(tp+1) == TK_PUNC && tokstr(tp+1) == "}"){
			tp += 2;
			continue;
		}
		oldtp := tp;
		s := parseStatement();
		if(s != nil)
			nodeadd(n, s);
		if(tp == oldtp && s == nil && perr == "")
			break;
	}
	expectp("}");
	noin = sv;
	usingok = olduse;
	single_stmt = oldss;
	return n;
}

isFuncLabel(n: ref Node): int
{
	if(n == nil)
		return 0;
	if(n.k == NK_FUNCDECL)
		return 1;
	if(n.k == NK_LABEL)
		return isFuncLabel(n.a);
	return 0;
}

parseSingleStmt(): ref Node
{
	oldss := single_stmt;
	single_stmt = 1;
	s := parseStatement();
	single_stmt = oldss;
	return s;
}

parseLabelStmt(): ref Node
{
	lab := cur().s;
	if(kwd(lab) != 0 || (lab == "await" &&
	   (asyncparse > 0 || staticdepth > 0 || moduleparse > 0)))
		perr = "SyntaxError: reserved word as label";
	tp += 2;
	body := parseSingleStmt();
	if(perr != "")
		return nil;
	if(body != nil){
		if(body.k == NK_VAR && body.s != "var")
			perr = "SyntaxError: lexical declaration in label";
		else if(body.k == NK_CLASSDECL)
			perr = "SyntaxError: class declaration in label";
		else if(body.k == NK_FUNCDECL && body.a != nil &&
		   (body.a.iv & (F_GEN | F_ASYNC)) != 0)
			perr = "SyntaxError: invalid function declaration in label";
	}
	n := mknode(NK_LABEL);
	n.s = lab;
	if(body != nil && body.k == NK_FUNCDECL)
		n.a = body;
	else
		n.a = wrapDecl(body);
	if(isFuncLabel(body) != 0)
		n.iv = 1;
	return n;
}

parseDecorators()
{
	while(perr == "" && punc("@")){
		tp++;
		n := parseUnary();
		if(n == nil && perr == "")
			perr = "SyntaxError: expected decorator";
	}
}

parseForUsingDecl(kind: int): ref Node
{
	n := mknode(NK_VAR);
	n.s = "const";
	n.usingk = kind;
	n.kids = nil;
	n.n = 0;
	for(;;){
		if(cur().k != TK_ID){
			perr = "SyntaxError: expected identifier";
			return n;
		}
		name := cur().s;
		if(kwd(name) != 0 ||
		   (name == "await" &&
		    (asyncparse > 0 || moduleparse > 0)) ||
		   name == "using" || name == "let")
			perr = "SyntaxError: reserved word as identifier";
		tp++;
		d := mknode(NK_DECL);
		d.s = name;
		d.a = mkid(name);
		if(eatp("="))
			d.b = parseAssign();
		n.kids = listadd(n.kids, n.n, d);
		n.n++;
		if(!eatp(","))
			break;
	}
	return n;
}

parseStatement(): ref Node
{
	t := cur();
	if(t.k == TK_EOF)
		return nil;
	if(punc("@")){
		parseDecorators();
		if(perr != "")
			return nil;
		if(!ideq("class")){
			perr = "SyntaxError: class expected after decorator";
			return nil;
		}
		if(single_stmt != 0){
			perr = "SyntaxError: class declaration in statement position";
			return nil;
		}
		t = cur();
	}
	if(punc("{"))
		return parseBlock();
	if(punc(";")){
		tp++;
		return mknode(NK_EMPTY);
	}
	if(t.k == TK_ID){
		if(t.esc != 0 && kwd(t.s) != 0){
			perr = "SyntaxError: reserved word as identifier";
			return nil;
		}
		if(t.s == "let" && tp + 1 < ntok &&
		   tokkind(tp+1) == TK_PUNC && tokstr(tp+1) == ":")
			return parseLabelStmt();
		if(usingok != 0 && asyncparse > 0 &&
		   t.s == "await" && t.esc == 0 &&
		   tp + 2 < ntok && tokid(tp+1, "using") &&
		   toknlget(tp+1) == 0 &&
		   tokkind(tp+2) == TK_ID &&
		   toknlget(tp+2) == 0 &&
		   tokstr(tp+2) != "="){
			tp++;
			return parseUsing(2);
		}
		if(usingok != 0 && t.s == "using" && t.esc == 0 &&
		   tp + 1 < ntok && tokkind(tp+1) == TK_ID &&
		   toknlget(tp+1) == 0)
			return parseUsing(1);
		if(single_stmt != 0 && t.s == "let" && t.esc == 0){
			if(tp + 1 < ntok &&
			   tokkind(tp+1) == TK_PUNC &&
			   tokstr(tp+1) == "["){
				perr = "SyntaxError: lexical declaration in statement position";
				return nil;
			}
			e := parseExpr();
			semi();
			if(perr != "" || e == nil)
				return nil;
			return e;
		}
		if(t.s == "var" || t.s == "const" ||
		   (t.s == "let" && t.esc == 0 && tp + 1 < ntok &&
		    (tokkind(tp+1) == TK_ID ||
		     (tokkind(tp+1) == TK_PUNC &&
		      (tokstr(tp+1) == "[" || tokstr(tp+1) == "{")))))
			return parseVar(t.s);
		if(t.s == "function")
			return parseFunctionDecl(0, 0);
		if(t.s == "async" && t.esc == 0 && tp + 1 < ntok &&
		   tokstr(tp+1) == "function" &&
		   tokescget(tp+1) == 0 && toknlget(tp+1) == 0){
			tp++;
			ad := parseFunctionDecl(1, 0);
			if(ad != nil && ad.a != nil)
				ad.a.iv = ad.a.iv | F_ASYNC;
			return ad;
		}
		if(t.s == "if")
			return parseIf();
		if(t.s == "while")
			return parseWhile();
		if(t.s == "with")
			return parseWith();
		if(t.s == "do")
			return parseDoWhile();
		if(t.s == "for")
			return parseFor();
		if(t.s == "return")
			return parseReturn();
		if(t.s == "break" || t.s == "continue")
			return parseBreakCont(t.s);
		if(t.s == "throw")
			return parseThrow();
		if(t.s == "try")
			return parseTry();
		if(t.s == "switch")
			return parseSwitch();
		if(t.s == "debugger"){
			tp++;
			semi();
			return mknode(NK_EMPTY);
		}
		if(t.s == "class" && tp + 1 < ntok &&
		   tokkind(tp+1) == TK_ID){
			cn := parseClass();
			d := mknode(NK_CLASSDECL);
			d.s = cn.s;
			d.a = cn;
			return d;
		}
		# label?
		if(tp + 1 < ntok && tokkind(tp+1) == TK_PUNC &&
		   tokstr(tp+1) == ":")
			return parseLabelStmt();
	}
	e := parseExpr();
	semi();
	if(perr != "" || e == nil)
		return nil;
	return e;
}

parseVar(kind: string): ref Node
{
	tp++;
	n := mknode(NK_VAR);
	n.s = kind;
	n.kids = nil;
	n.n = 0;
	for(;;){
		if(punc("[") || punc("{")){
			pat := parseBindingPattern();
			if(perr != "") return n;
			d := mknode(NK_DECL);
			d.s = "";
			d.a = pat;
			if(eatp("="))
				d.b = parseAssign();
			else
				perr = "SyntaxError: missing initializer in destructuring declaration";
			n.kids = listadd(n.kids, n.n, d);
			n.n++;
			if(!eatp(","))
				break;
			continue;
		}
		name := expectid();
		if(perr != "") return n;
		if(kwd(name) || (name == "await" &&
		   (asyncparse > 0 || staticdepth > 0 || moduleparse > 0)) ||
		   (n.s != "var" && name == "let"))
			perr = "SyntaxError: reserved word as identifier";
		d := mknode(NK_DECL);
		d.s = name;
		d.a = mkid(name);
		if(eatp("="))
			d.b = parseAssign();
		else if(n.s == "const")
			perr = "SyntaxError: missing initializer in const declaration";
		n.kids = listadd(n.kids, n.n, d);
		n.n++;
		if(!eatp(","))
			break;
	}
	semi();
	return n;
}

parseFunctionExpr(asyncf: int): ref Node
{
	start0 := tokp0get(tp);
	if(asyncf != 0 && tp > 0)
		start0 = tokp0get(tp-1);
	tp++;
	gen := 0;
	if(punc("*")){
		tp++;
		gen = 1;
	}
	oldasp := asyncparse;
	oldgen := genparse;
	oldinp := inparams;
	oldstat := staticdepth;
	staticdepth = 0;
	asyncparse = 0;
	genparse = 0;
	name := "";
	if(cur().k == TK_ID){
		name = cur().s;
		if(kwd(name) != 0 ||
		   (gen != 0 && name == "yield") ||
		   (name == "await" &&
		    (asyncf != 0 || moduleparse > 0)))
			perr = "SyntaxError: reserved word as identifier";
		tp++;
	}
	if(asyncf != 0)
		asyncparse = 1;
	else
		asyncparse = 0;
	if(gen != 0)
		genparse = 1;
	else
		genparse = 0;
	oldevp := evallow;
	evallow = EV_NEWTARGET | EV_ARGUMENTS;
	oldnoarg := noarguments;
	noarguments = 0;
	inparams = 1;
	expectp("(");
	(nil2, params) := parseParams();
	inparams = 0;
	body := parseBlock();
	if(body != nil)
		body.fb = 1;
	evallow = oldevp;
	noarguments = oldnoarg;
	asyncparse = oldasp;
	genparse = oldgen;
	inparams = oldinp;
	staticdepth = oldstat;
	n := mknode(NK_FUNC);
	n.s = name;
	n.kids = params;
	n.n = len params;
	n.a = body;
	if(tp > 0 && tp - 1 < ntok &&
	   start0 <= tokp1get(tp-1))
		n.src = srcs[start0:tokp1get(tp-1)];
	if(name != "")
		n.iv = n.iv | F_NAMEDEXPR;
	if(gen != 0)
		n.iv = n.iv | F_GEN;
	if(asyncf != 0)
		n.iv = n.iv | F_ASYNC;
	return n;
}

parseFunctionDecl(asyncf: int, allowanon: int): ref Node
{
	start0 := tokp0get(tp);
	if(asyncf != 0 && tp > 0)
		start0 = tokp0get(tp-1);
	tp++;
	gen := 0;
	if(punc("*")){
		tp++;
		gen = 1;
	}
	name := "";
	if(cur().k == TK_ID){
		name = expectid();
		if(kwd(name) ||
		   (name == "await" &&
		    (asyncparse > 0 || staticdepth > 0 || moduleparse > 0)))
			perr = "SyntaxError: reserved word as identifier";
	}else if(allowanon == 0){
		perr = "SyntaxError: expected identifier";
	}
	oldevd := evallow;
	evallow = EV_NEWTARGET | EV_ARGUMENTS;
	oldnoargd := noarguments;
	noarguments = 0;
	oldgen2 := genparse;
	oldinp2 := inparams;
	oldasp2d := asyncparse;
	oldstat2 := staticdepth;
	staticdepth = 0;
	if(asyncf != 0)
		asyncparse = 1;
	else
		asyncparse = 0;
	if(gen != 0)
		genparse = 1;
	else
		genparse = 0;
	inparams = 1;
	expectp("(");
	(nil2, params) := parseParams();
	inparams = 0;
	body := parseBlock();
	if(body != nil)
		body.fb = 1;
	evallow = oldevd;
	noarguments = oldnoargd;
	genparse = oldgen2;
	inparams = oldinp2;
	asyncparse = oldasp2d;
	staticdepth = oldstat2;
	fnode := mknode(NK_FUNC);
	fnode.s = name;
	fnode.kids = params;
	fnode.n = len params;
	fnode.a = body;
	if(tp > 0 && tp - 1 < ntok &&
	   start0 <= tokp1get(tp-1))
		fnode.src = srcs[start0:tokp1get(tp-1)];
	if(gen != 0)
		fnode.iv = fnode.iv | F_GEN;
	d := mknode(NK_FUNCDECL);
	d.s = name;
	d.a = fnode;
	return d;
}

parseParams(): (ref Node, array of ref Node)
{
	params: array of ref Node;
	np := 0;
	while(perr == "" && tp < ntok && !punc(")")){
		restflag := 0;
		if(punc("...")){
			tp++;
			restflag = 1;
		}
		p := parseBindingTarget();
		if(p == nil || perr != "")
			break;
		if(p.k == NK_IDENT){
			if(kwd(p.s))
				perr = "SyntaxError: reserved word as identifier";
			params = listadd(params, np, p);
		}else if(p.k == NK_ASSIGN && p.a != nil && p.a.k == NK_IDENT){
			id := p.a;
			p.a = mkid(id.s);
			id.a = p;
			params = listadd(params, np, id);
		}else{
			syn := mkid("$parg" + sys->sprint("%d", np));
			syn.a = p;
			params = listadd(params, np, syn);
		}
		if(restflag != 0){
			if(p.k == NK_ASSIGN)
				perr = "SyntaxError: rest parameter may not have initializer";
			params[np].iv = 1;
		}
		np++;
		if(!eatp(","))
			break;
		if(restflag != 0){
			perr = "SyntaxError: rest parameter must be last formal parameter";
			break;
		}
	}
	expectp(")");
	return (nil, params);
}

# ---------------- binding patterns ----------------

# A binding pattern is an NK_ARRAY or NK_OBJECT node with iv = 1. Array
# elements are nil (elision), a binding target, NK_ASSIGN (target with
# default) or NK_REST; object properties are NK_PROP with .s = key and
# .a = target (or NK_REST with .s = "...").
parseBindingPattern(): ref Node
{
	if(punc("[")){
		tp++;
		n := mknode(NK_ARRAY);
		n.iv = 1;
		n.kids = nil;
		n.n = 0;
		while(perr == "" && tp < ntok && !punc("]")){
			if(punc(",")){
				n.kids = listadd(n.kids, n.n, nil);
				n.n++;
				tp++;
				continue;
			}
			if(punc("...")){
				tp++;
				r := mknode(NK_REST);
				r.a = parseBindingTarget();
				if(r.a != nil && r.a.k == NK_ASSIGN)
					perr = "SyntaxError: rest element may not have initializer";
				n.kids = listadd(n.kids, n.n, r);
				n.n++;
				break;
			}
			n.kids = listadd(n.kids, n.n, parseBindingTarget());
			n.n++;
			if(!eatp(","))
				break;
		}
		expectp("]");
		return n;
	}
	if(punc("{")){
		tp++;
		n := mknode(NK_OBJECT);
		n.iv = 1;
		n.kids = nil;
		n.n = 0;
		while(perr == "" && tp < ntok && !punc("}")){
			if(punc("...")){
				tp++;
				p := mknode(NK_PROP);
				p.s = "...";
				p.a = parseBindingTarget();
				if(p.a != nil && p.a.k == NK_ASSIGN)
					perr = "SyntaxError: rest element may not have initializer";
				n.kids = listadd(n.kids, n.n, p);
				n.n++;
				break;
			}
			key := "";
			keyk := 0;
			computed: ref Node = nil;
			if(punc("[")){
				tp++;
				oldnocb := noin;
				noin = 0;
				computed = parseAssign();
				noin = oldnocb;
				expectp("]");
			}else if(cur().k == TK_ID || cur().k == TK_STR ||
			   cur().k == TK_NUM || cur().k == TK_BIG){
				keyk = cur().k;
				if(keyk == TK_NUM)
					key = numkey(cur());
				else if(keyk == TK_BIG)
					key = bigkey(cur());
				else
					key = cur().s;
				tp++;
			}else{
				perr = "expected property name";
				break;
			}
			p := mknode(NK_PROP);
			p.s = key;
			if(computed != nil){
				p.iv = p.iv | OF_COMPUTED;
				p.c = computed;
				if(!eatp(":")){
					perr = "SyntaxError: expected ':'";
					break;
				}
				p.a = parseBindingTarget();
			}else if(eatp(":"))
				p.a = parseBindingTarget();
			else{
				if(keyk != TK_ID)
					perr = "SyntaxError: invalid shorthand property";
				else if(kwd(key))
					perr = "SyntaxError: reserved word as identifier";
				else if(key == "await" &&
				   (asyncparse > 0 || staticdepth > 0 || moduleparse > 0))
					perr = "SyntaxError: await is not allowed";
				id := mkid(key);
				if(eatp("=")){
					as := mknode(NK_ASSIGN);
					as.s = "=";
					as.a = id;
					as.b = parseAssign();
					p.a = as;
				}else
					p.a = id;
			}
			n.kids = listadd(n.kids, n.n, p);
			n.n++;
			if(!eatp(","))
				break;
		}
		expectp("}");
		return n;
	}
	return nil;
}

parseBindingTarget(): ref Node
{
	p := parseBindingPattern();
	if(p != nil){
		if(eatp("=")){
			as := mknode(NK_ASSIGN);
			as.s = "=";
			as.a = p;
			as.b = parseAssign();
			return as;
		}
		return p;
	}
	name := expectid();
	if(perr != "")
		return mkid("");
	if(kwd(name))
		perr = "SyntaxError: reserved word as identifier";
	if(name == "await" && (asyncparse > 0 || staticdepth > 0 || moduleparse > 0))
		perr = "SyntaxError: await is not allowed";
	if(name == "yield" && genparse > 0)
		perr = "SyntaxError: yield is not allowed";
	t := mkid(name);
	if(eatp("=")){
		as := mknode(NK_ASSIGN);
		as.s = "=";
		as.a = t;
		as.b = parseAssign();
		return as;
	}
	return t;
}

# add every bound name of a pattern to the function's locals
collectPat(c: ref CC, n: ref Node)
{
	if(n == nil)
		return;
	case n.k {
	NK_IDENT =>
		if(n.s != "")
			addvar(c, n.s);
	NK_ARRAY =>
		for(i := 0; i < n.n; i++)
			if(n.kids[i] != nil)
				collectPat(c, n.kids[i]);
	NK_OBJECT =>
		for(i := 0; i < n.n; i++)
			if(n.kids[i] != nil)
				collectPat(c, n.kids[i].a);
	NK_PROP =>
		collectPat(c, n.a);
	NK_ASSIGN or NK_REST =>
		collectPat(c, n.a);
	}
}

# mark a parsed literal as an assignment pattern, rejecting invalid targets
toPat(n: ref Node): int
{
	if(n == nil)
		return 0;
	if(n.paren != 0 &&
	   (n.k == NK_ARRAY || n.k == NK_OBJECT || n.k == NK_ASSIGN))
		return 0;
	case n.k {
	NK_IDENT or NK_MEMBER or NK_INDEX or NK_PRIVMEMBER =>
		if(n.opt != 0 || n.optany != 0)
			return 0;
		return 1;
	NK_ASSIGN =>
		if(n.s != "=")
			return 0;
		return toPat(n.a);
	NK_ARRAY =>
		for(i := 0; i < n.n; i++){
			kid := n.kids[i];
			if(kid == nil)
				continue;
			if(kid.k == NK_SPREAD){
				if(i != n.n - 1 || kid.gl != 0)
					return 0;
				if(kid.a != nil &&
				   (kid.a.k == NK_ASSIGN ||
				    kid.a.k == NK_REST))
					return 0;
				kid.k = NK_REST;
				if(!toPat(kid.a))
					return 0;
				continue;
			}
			if(kid.k == NK_REST){
				if(i != n.n - 1 || kid.a == nil ||
				   kid.a.k == NK_ASSIGN)
					return 0;
				if(!toPat(kid.a))
					return 0;
				continue;
			}
			if(kid.k == NK_ASSIGN &&
			   (kid.a == nil || kid.a.k == NK_ASSIGN ||
			    kid.a.k == NK_REST))
				return 0;
			if(!toPat(kid))
				return 0;
		}
		n.iv = 1;
		n.asg = 1;
		return 1;
	NK_OBJECT =>
		for(i := 0; i < n.n; i++){
			p := n.kids[i];
			if(p == nil)
				return 0;
			if(p.k == NK_SPREAD){
				if(i != n.n - 1 || p.gl != 0)
					return 0;
				if(p.a != nil &&
				   (p.a.k == NK_ASSIGN ||
				    p.a.k == NK_REST))
					return 0;
				p.k = NK_PROP;
				p.s = "...";
				p.iv = 0;
				if(!toPat(p.a))
					return 0;
				continue;
			}
			if(p.k != NK_PROP)
				return 0;
			if(p.s == "..."){
				if(i != n.n - 1)
					return 0;
				if(!toPat(p.a))
					return 0;
				continue;
			}
			if(p.b != nil)
				return 0;
			if(p.a != nil && p.a.k == NK_ASSIGN &&
			   (p.a.a == nil || p.a.a.k == NK_ASSIGN ||
			    p.a.a.k == NK_REST))
				return 0;
			if(!toPat(p.a))
				return 0;
		}
		n.iv = 1;
		n.asg = 1;
		return 1;
	}
	return 0;
}

# create a scratch local for pattern destructuring
newtemp(c: ref CC): int
{
	idx := addvarunique(c, " <pat" + sys->sprint("%d", c.ntmp) + ">");
	c.ntmp++;
	return idx;
}

addwithlocal(c: ref CC): int
{
	return addvarunique(c, "<with" + sys->sprint("%d", c.nvar) + ">");
}

captureWiths(fc: ref CC, pc: ref CC)
{
	if(pc == nil || pc.nwith == 0)
		return;
	for(wi := 0; wi < pc.nwith; wi++){
		pslot := pc.withs[wi];
		if(pslot < 0 || pslot >= len pc.vars)
			continue;
		pname := pc.vars[pslot];
		(rk, ridx) := resolve(fc, pname);
		if(rk != 3)
			continue;
		cwn := "<cw" + sys->sprint("%d", fc.nvar) + ">";
		lslot := addvar(fc, cwn);
		emitop(fc, "get_var_ref");
		emit16(fc, ridx);
		putloc(fc, lslot);
		pushwith(fc, lslot);
	}
	fc.cwith = fc.nwith;
}

captureEvalScope(fc: ref CC, pc: ref CC)
{
	resolve(fc, " <home>");
	resolve(fc, " <super>");
	resolve(fc, " <superfunc>");
	resolve(fc, " <newtarget>");
	resolve(fc, "this.active_func");
	for(q := pc; q != nil; q = q.parent){
		for(j := q.nalias - 1; j >= 0; j--){
			nm := q.aliasFrom[j];
			if(nm != "" && genhidden(nm) == 0)
				resolve(fc, nm);
		}
		for(i := 0; i < q.nparam; i++){
			nm := q.params[i];
			if(nm != "" && genhidden(nm) == 0)
				resolve(fc, nm);
		}
		for(i = 0; i < q.nvar; i++){
			nm := q.vars[i];
			if(nm != "" && genhidden(nm) == 0)
				resolve(fc, nm);
		}
		for(i = 0; i < q.ncl; i++){
			nm := q.clos[i];
			if(nm != "" && genhidden(nm) == 0)
				resolve(fc, nm);
		}
	}
}

addPB(fc: ref CC, orig: string, hid: string)
{
	na := array[fc.npb + 1] of string;
	nb := array[fc.npb + 1] of string;
	for(i := 0; i < fc.npb; i++){
		na[i] = fc.pborig[i];
		nb[i] = fc.pbhidden[i];
	}
	na[fc.npb] = orig;
	nb[fc.npb] = hid;
	fc.pborig = na;
	fc.pbhidden = nb;
	fc.npb++;
}

renameBodyPat(fc: ref CC, pat: ref Node)
{
	if(pat == nil)
		return;
	case pat.k {
	NK_IDENT =>
		if(pat.s == "")
			return;
		orig := pat.s;
		hid := "$bd" + sys->sprint("%d", ncatch);
		ncatch++;
		pat.s = hid;
		addPB(fc, orig, hid);
	NK_ARRAY =>
		for(rai := 0; rai < pat.n; rai++)
			renameBodyPat(fc, pat.kids[rai]);
	NK_OBJECT =>
		for(roi := 0; roi < pat.n; roi++)
			if(pat.kids[roi] != nil)
				renameBodyPat(fc, pat.kids[roi].a);
	NK_ASSIGN or NK_REST or NK_PROP =>
		renameBodyPat(fc, pat.a);
	}
}

renameParamBodyVars(fc: ref CC, n: ref Node)
{
	if(n == nil)
		return;
	case n.k {
	NK_FUNC or NK_ARROW or NK_CLASS or NK_CLASSDECL =>
		return;
	NK_FUNCDECL =>
		if(n.d == nil && n.s != ""){
			orig := n.s;
			hid := "$bd" + sys->sprint("%d", ncatch);
			ncatch++;
			n.s = hid;
			addPB(fc, orig, hid);
		}
		return;
	NK_VAR =>
		if(n.s == "var"){
			for(rvi := 0; rvi < n.n; rvi++){
				d := n.kids[rvi];
				if(d == nil)
					continue;
				if(d.a != nil &&
				   (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT))
					renameBodyPat(fc, d.a);
				else if(d.s != ""){
					orig := d.s;
					hid := "$bd" +
						sys->sprint("%d", ncatch);
					ncatch++;
					d.s = hid;
					addPB(fc, orig, hid);
				}
			}
		}
		return;
	NK_BLOCK or NK_PROGRAM or NK_SWITCH =>
		for(rsi := 0; rsi < n.n; rsi++)
			renameParamBodyVars(fc, n.kids[rsi]);
	NK_CASE =>
		for(rci := 0; rci < n.n; rci++)
			renameParamBodyVars(fc, n.kids[rci]);
	NK_IF =>
		renameParamBodyVars(fc, n.b);
		renameParamBodyVars(fc, n.c);
	NK_WHILE or NK_DOWHILE or NK_WITH =>
		renameParamBodyVars(fc, n.b);
	NK_LABEL =>
		renameParamBodyVars(fc, n.a);
	NK_FOR or NK_FORIN =>
		renameParamBodyVars(fc, n.a);
		renameParamBodyVars(fc, n.d);
	NK_TRY =>
		renameParamBodyVars(fc, n.a);
		renameParamBodyVars(fc, n.b);
		renameParamBodyVars(fc, n.c);
	}
}

renameBodyLex(fc: ref CC, body: ref Node)
{
	if(body == nil || body.k != NK_BLOCK)
		return;
	for(bi := 0; bi < body.n; bi++){
		k := body.kids[bi];
		if(k == nil || k.k != NK_VAR || k.s == "var")
			continue;
		for(bj := 0; bj < k.n; bj++){
			d := k.kids[bj];
			if(d == nil)
				continue;
			if(d.a != nil &&
			   (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT))
				renameBodyPat(fc, d.a);
			else if(d.s != ""){
				orig := d.s;
				hid := "$bd" + sys->sprint("%d", ncatch);
				ncatch++;
				d.s = hid;
				addPB(fc, orig, hid);
			}
		}
	}
}

# class body element kinds (NK_CELT.iv)
CE_STATIC: con 1;
CE_KINDMASK: con 6;	# 0 method, 2 getter, 4 setter
CE_COMPUTED: con 8;
CE_FIELD: con 16;
CE_PRIVATE: con 32;
CE_GEN: con 64;
CE_ASYNC: con 128;
CE_SBLOCK: con 256;
CE_AUTOACC: con 512;
autoaccn: int;

parseClassElement(): ref Node
{
	startp := tokp0get(tp);
	staticf := 0;
	kind := 0;
	gen := 0;
	asyncf := 0;
	accpub := 0;
	if(ideq("static")){
		# `static` is a member name when followed by a call or initializer
		nm := "";
		if(tp + 1 < ntok)
			nm = tokstr(tp+1);
		if(nm == "(" || nm == "=" || nm == ";" || nm == "}"){
			# plain member named static
		}else{
			tp++;
			staticf = 1;
			startp = tokp0get(tp);
			if(punc("{")){
				e := mknode(NK_CELT);
				e.iv = CE_STATIC | CE_SBLOCK;
				oldasp := asyncparse;
				oldgen := genparse;
				oldna := noarguments;
				oldeve := evallow;
				asyncparse = 0;
				genparse = 0;
				noarguments = 1;
				evallow = EV_NEWTARGET | EV_SUPERPROP;
				staticdepth++;
				e.a = parseBlock();
				if(e.a != nil && perr == ""){
					le := checkLabels(e.a, nil);
					if(le != "")
						perr = le;
				}
				staticdepth--;
				evallow = oldeve;
				noarguments = oldna;
				asyncparse = oldasp;
				genparse = oldgen;
				return e;
			}
		}
	}
	if(ideq("accessor") && tp + 1 < ntok &&
	   toknlget(tp+1) == 0){
		nt := tokget(tp+1);
		isnm := nt.k == TK_ID || nt.k == TK_STR ||
			nt.k == TK_NUM || nt.k == TK_BIG ||
			(nt.k == TK_PUNC &&
			 (nt.s == "[" || nt.s == "#"));
		if(isnm){
			if(nt.k == TK_PUNC && nt.s == "#")
				tp++;
			else{
				tp++;
				accpub = 1;
			}
		}
	}
	if(ideq("async")){
		nm := "";
		if(tp + 1 < ntok)
			nm = tokstr(tp+1);
		if(nm != "(" && nm != "=" && nm != ";"){
			tp++;
			asyncf = 1;
		}
	}
	if(ideq("get") || ideq("set")){
		nm := "";
		if(tp + 1 < ntok)
			nm = tokstr(tp+1);
		if(nm != "(" && nm != "=" && nm != ";" &&
		   nm != "}" && nm != "*"){
			if(ideq("get"))
				kind = 2;
			else
				kind = 4;
			tp++;
		}
	}
	if(punc("*")){
		tp++;
		gen = 1;
	}
	e := mknode(NK_CELT);
	e.iv = staticf | kind | (gen << 6) | (asyncf << 7);
	if(punc("[")){
		tp++;
		e.iv = e.iv | CE_COMPUTED;
		oldnoce := noin;
		noin = 0;
		e.a = parseAssign();
		noin = oldnoce;
		expectp("]");
		e.s = "";
	}else if(punc("#")){
		tp++;
		nm := privname();
		e.iv = e.iv | CE_PRIVATE;
		e.s = "#" + nm;
	}else{
		t := cur();
		if(t.k == TK_ID || t.k == TK_STR || t.k == TK_NUM ||
		   t.k == TK_BIG){
			if(t.k == TK_NUM)
				e.s = numkey(t);
			else if(t.k == TK_BIG)
				e.s = bigkey(t);
			else
				e.s = t.s;
			tp++;
		}else{
			perr = "expected class element name";
			return nil;
		}
	}
	if(punc("(")){
		if(accpub != 0){
			perr = "SyntaxError: invalid accessor";
			return nil;
		}
		if(e.s == "#constructor")
			perr = "SyntaxError: invalid method name";
		if((e.iv & (CE_COMPUTED | CE_PRIVATE)) == 0){
			if(e.s == "constructor" && staticf == 0 &&
			   (kind != 0 || gen != 0 || asyncf != 0))
				perr = "SyntaxError: invalid method name";
			if(e.s == "prototype" && staticf != 0)
				perr = "SyntaxError: invalid method name";
		}
		oldce := evallow;
		evallow = evallow | EV_NEWTARGET | EV_SUPERPROP | EV_ARGUMENTS;
		if(e.s == "constructor" && classderive != 0 &&
		   kind == 0 && staticf == 0 &&
		   (e.iv & CE_COMPUTED) == 0)
			evallow = evallow | EV_SUPERCALL;
		oldaspc := asyncparse;
		oldgenc := genparse;
		oldinpc := inparams;
		oldnac := noarguments;
		oldstatc := staticdepth;
		staticdepth = 0;
		noarguments = 0;
		if(asyncf != 0)
			asyncparse = 1;
		else
			asyncparse = 0;
		if(gen != 0)
			genparse = 1;
		else
			genparse = 0;
		inparams = 1;
		expectp("(");
		(nil3, params) := parseParams();
		inparams = 0;
		if((kind == 2 && len params != 0) ||
		   (kind == 4 && (len params != 1 ||
		    (len params == 1 && (params[0].iv & 1) != 0)))){
			asyncparse = oldaspc;
			genparse = oldgenc;
			inparams = oldinpc;
			noarguments = oldnac;
			staticdepth = oldstatc;
			evallow = oldce;
			perr = "SyntaxError: invalid accessor";
			return nil;
		}
		body := parseBlock();
		if(body != nil)
			body.fb = 1;
		asyncparse = oldaspc;
		genparse = oldgenc;
		inparams = oldinpc;
		noarguments = oldnac;
		staticdepth = oldstatc;
		evallow = oldce;
		mfn := mknode(NK_FUNC);
		mfn.s = e.s;
		mfn.kids = params;
		mfn.n = len params;
		mfn.a = body;
		if(tp > 0 && tp - 1 < ntok &&
		   startp <= tokp1get(tp-1))
			mfn.src = srcs[startp:tokp1get(tp-1)];
		mfn.iv = mfn.iv | F_METHOD;
		if(gen != 0)
			mfn.iv = mfn.iv | F_GEN;
		if(asyncf != 0)
			mfn.iv = mfn.iv | F_ASYNC;
		e.b = mfn;
	}else{
		e.iv = e.iv | CE_FIELD;
		if(accpub != 0)
			e.iv = e.iv | CE_AUTOACC;
		if(e.s == "#constructor")
			perr = "SyntaxError: invalid field name";
		if((e.iv & (CE_COMPUTED | CE_PRIVATE)) == 0 &&
		   (e.s == "constructor" || e.s == "prototype"))
			perr = "SyntaxError: invalid field name";
		if(eatp("=")){
			oldcf := evallow;
			evallow = EV_NEWTARGET | EV_SUPERPROP;
			oldaspf := asyncparse;
			oldnaf := noarguments;
			asyncparse = 0;
			noarguments = 1;
			e.b = parseAssign();
			noarguments = oldnaf;
			asyncparse = oldaspf;
			evallow = oldcf;
		}
		semi();
	}
	return e;
}

makeAutoAcc(e: ref Node): array of ref Node
{
	backing := "#__autoacc_" + sys->sprint("%d", autoaccn);
	autoaccn++;
	fld := mknode(NK_CELT);
	fld.iv = (e.iv & CE_STATIC) | CE_FIELD | CE_PRIVATE;
	fld.s = backing;
	fld.b = e.b;
	pthis := mknode(NK_THIS);
	pm := mknode(NK_PRIVMEMBER);
	pm.a = pthis;
	pm.s = backing;
	ret := mknode(NK_RETURN);
	ret.a = pm;
	gb := mknode(NK_BLOCK);
	gb.kids = listadd(gb.kids, 0, ret);
	gb.n = 1;
	gb.fb = 1;
	gm := mknode(NK_FUNC);
	gm.s = e.s;
	gm.a = gb;
	gm.iv = F_METHOD;
	get := mknode(NK_CELT);
	get.iv = (e.iv & (CE_STATIC | CE_COMPUTED)) | 2;
	get.s = e.s;
	get.a = e.a;
	get.b = gm;
	pthis2 := mknode(NK_THIS);
	pm2 := mknode(NK_PRIVMEMBER);
	pm2.a = pthis2;
	pm2.s = backing;
	av := mkid("__av");
	as := mknode(NK_ASSIGN);
	as.s = "=";
	as.a = pm2;
	as.b = av;
	sb := mknode(NK_BLOCK);
	sb.kids = listadd(sb.kids, 0, as);
	sb.n = 1;
	sb.fb = 1;
	sm := mknode(NK_FUNC);
	sm.s = e.s;
	sm.kids = listadd(sm.kids, 0, mkid("__av"));
	sm.n = 1;
	sm.a = sb;
	sm.iv = F_METHOD;
	set := mknode(NK_CELT);
	set.iv = (e.iv & (CE_STATIC | CE_COMPUTED)) | 4;
	set.s = e.s;
	set.a = e.a;
	set.b = sm;
	res := array[3] of ref Node;
	res[0] = fld;
	res[1] = get;
	res[2] = set;
	return res;
}

parseClass(): ref Node
{
	startp := tokp0get(tp);
	ctorseen := 0;
	pnm := array[256] of {* => ""};
	pkd := array[256] of {* => 0};
	pst := array[256] of {* => 0};
	npn := 0;
	classdepth++;
	tp++;	# class
	n := mknode(NK_CLASS);
	n.s = "";
	if(cur().k == TK_ID && !ideq("extends") && !punc("{")){
		n.s = cur().s;
		if(kwd(n.s) != 0 || badstrictname(n.s) != 0 ||
		   (n.s == "await" &&
		    (asyncparse > 0 || staticdepth > 0 || moduleparse > 0)) ||
		   (n.s == "yield" && genparse > 0))
			perr = "SyntaxError: reserved word as identifier";
		tp++;
	}
	if(ideq("extends")){
		tp++;
		n.a = parseUnary();
		if(n.a != nil && n.a.paren == 0 &&
		   (n.a.k == NK_ARROW || n.a.k == NK_ASSIGN ||
		    n.a.k == NK_BIN || n.a.k == NK_LOGIC ||
		    n.a.k == NK_COND || n.a.k == NK_SEQ ||
		    n.a.k == NK_UN || n.a.k == NK_AWAIT ||
		    n.a.k == NK_YIELD || n.a.k == NK_PRE ||
		    n.a.k == NK_POST || n.a.k == NK_UN))
			perr = "SyntaxError: invalid class heritage";
	}
	oldcd := classderive;
	classderive = 0;
	if(n.a != nil)
		classderive = 1;
	expectp("{");
	while(perr == "" && tp < ntok && !punc("}")){
		if(punc("@")){
			parseDecorators();
			continue;
		}
		if(eatp(";"))
			continue;
		e := parseClassElement();
		if(e == nil)
			break;
		batch: array of ref Node = nil;
		nb := 0;
		if((e.iv & CE_AUTOACC) != 0){
			batch = makeAutoAcc(e);
			nb = 3;
		}else{
			batch = array[1] of ref Node;
			batch[0] = e;
			nb = 1;
		}
		for(bi := 0; bi < nb; bi++){
			ee := batch[bi];
			if((ee.iv & (CE_FIELD | CE_SBLOCK |
			   CE_PRIVATE | CE_COMPUTED | CE_STATIC |
			   CE_KINDMASK)) == 0 && ee.s == "constructor"){
				ctorseen++;
				if(ctorseen > 1)
					perr = "SyntaxError: duplicate constructor";
			}
			if((ee.iv & CE_PRIVATE) != 0){
				kd := 1;
				if((ee.iv & (CE_FIELD | CE_SBLOCK)) == 0){
					kk := (ee.iv & CE_KINDMASK) >> 1;
					if(kk == 0)
						kd = 2;
					else if(kk == 1)
						kd = 3;
					else
						kd = 4;
				}
				stf := 0;
				if((ee.iv & CE_STATIC) != 0)
					stf = 1;
				for(i := 0; i < npn; i++)
					if(pnm[i] == ee.s &&
					   !(kd >= 3 && pkd[i] >= 3 &&
					     kd != pkd[i] &&
					     pst[i] == stf))
						perr = "SyntaxError: duplicate private name";
				if(npn < len pnm){
					pnm[npn] = ee.s;
					pkd[npn] = kd;
					pst[npn] = stf;
					npn++;
				}
			}
			nodeadd(n, ee);
		}
	}
	expectp("}");
	if(n.kids != nil)
		n.kids = n.kids[0:n.n];
	if(tp > 0 && tp - 1 < ntok && startp <= tokp1get(tp-1))
		n.src = srcs[startp:tokp1get(tp-1)];
	classderive = oldcd;
	classdepth--;
	return n;
}

# a function declaration in a single-statement position (if/else/loop body,
# label, case clause) is block-level for Annex B purposes
wrapDecl(s: ref Node): ref Node
{
	if(s != nil && s.k == NK_FUNCDECL){
		b := mknode(NK_BLOCK);
		b.kids = nil;
		b.kids = listadd(b.kids, 0, s);
		b.n = 1;
		return b;
	}
	return s;
}

parseIf(): ref Node
{
	tp++;
	expectp("(");
	n := mknode(NK_IF);
	n.a = parseExpr();
	expectp(")");
	b0 := parseSingleStmt();
	if(b0 != nil && b0.k == NK_LABEL && b0.iv != 0)
		perr = "SyntaxError: function declaration in statement position";
	else if(b0 != nil && b0.k == NK_FUNCDECL){
		if(b0.a != nil &&
		   (b0.a.iv & (F_GEN | F_ASYNC)) != 0)
			perr = "SyntaxError: invalid function declaration";
		else
			n.iv = 1;
	}else if(b0 != nil && b0.k == NK_CLASSDECL)
		perr = "SyntaxError: class declaration in statement position";
	else if(b0 != nil && b0.k == NK_VAR && b0.s != "var")
		perr = "SyntaxError: lexical declaration in statement position";
	n.b = wrapDecl(b0);
	if(ideq("else")){
		tp++;
		c0 := parseSingleStmt();
		if(c0 != nil && c0.k == NK_LABEL && c0.iv != 0)
			perr = "SyntaxError: function declaration in statement position";
		else if(c0 != nil && c0.k == NK_FUNCDECL){
			if(c0.a != nil &&
			   (c0.a.iv & (F_GEN | F_ASYNC)) != 0)
				perr = "SyntaxError: invalid function declaration";
			else
				n.iv = 1;
		}else if(c0 != nil && c0.k == NK_CLASSDECL)
			perr = "SyntaxError: class declaration in statement position";
		else if(c0 != nil && c0.k == NK_VAR && c0.s != "var")
			perr = "SyntaxError: lexical declaration in statement position";
		n.c = wrapDecl(c0);
	}
	return n;
}

rejectFuncStmt(s: ref Node): ref Node
{
	if(s != nil && s.k == NK_FUNCDECL)
		perr = "SyntaxError: function declaration in statement position";
	else if(s != nil && s.k == NK_LABEL && s.iv != 0)
		perr = "SyntaxError: function declaration in statement position";
	else if(s != nil && s.k == NK_CLASSDECL)
		perr = "SyntaxError: class declaration in statement position";
	else if(s != nil && s.k == NK_VAR && s.s != "var")
		perr = "SyntaxError: lexical declaration in statement position";
	return wrapDecl(s);
}

forLexConflict(head: ref Node, body: ref Node): string
{
	if(head == nil || head.k != NK_VAR || head.s == "var")
		return "";
	names: array of string = nil;
	for(i := 0; i < head.n; i++){
		d := head.kids[i];
		if(d == nil)
			continue;
		if(d.a != nil && (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT))
			names = patAllNames(names, d.a);
		else if(d.s != "")
			names = addname(names, len names, d.s);
	}
	cvskipfunc = 1;
	(bn, nbn) := collectVarNames(nil, 0, body);
	cvskipfunc = 0;
	for(i = 0; i < len names; i++)
		for(j := 0; j < nbn; j++)
			if(names[i] == bn[j])
				return "SyntaxError: redeclaration of " +
					names[i];
	return "";
}

parseWhile(): ref Node
{
	tp++;
	expectp("(");
	n := mknode(NK_WHILE);
	n.a = parseExpr();
	expectp(")");
	n.b = rejectFuncStmt(parseSingleStmt());
	return n;
}

parseWith(): ref Node
{
	tp++;
	expectp("(");
	n := mknode(NK_WITH);
	n.a = parseExpr();
	expectp(")");
	n.b = rejectFuncStmt(parseSingleStmt());
	return n;
}

parseDoWhile(): ref Node
{
	tp++;
	n := mknode(NK_DOWHILE);
	n.b = rejectFuncStmt(parseSingleStmt());
	if(!ideq("while")){
		perr = "expected while";
		return n;
	}
	tp++;
	expectp("(");
	n.a = parseExpr();
	expectp(")");
	eatp(";");
	return n;
}

forUsingStart(): int
{
	if(ideq("await") && asyncparse > 0 && tp + 2 < ntok &&
	   tokid(tp+1, "using") && toknlget(tp+1) == 0 &&
	   tokkind(tp+2) == TK_ID && toknlget(tp+2) == 0)
		return 2;
	if(ideq("using") && tp + 1 < ntok && toknlget(tp+1) == 0 &&
	   tokkind(tp+1) == TK_ID){
		if(tokstr(tp+1) == "of"){
			if(tp + 2 < ntok &&
			   tokkind(tp+2) == TK_PUNC &&
			   tokstr(tp+2) == "=")
				return 1;
			return 0;
		}
		return 1;
	}
	return 0;
}

parseFor(): ref Node
{
	oldno := noin;
	tp++;
	n := mknode(NK_FOR);
	if(ideq("await")){
		if(asyncparse == 0){
			perr = "SyntaxError: await is only valid in async functions";
			return n;
		}
		tp++;
		n.fa = 1;
	}
	expectp("(");
	uk := forUsingStart();
	if(uk != 0){
		if(uk == 2)
			tp += 2;
		else
			tp++;
		noin = 1;
		vn0 := parseForUsingDecl(uk);
		noin = oldno;
		n.a = vn0;
		if(ideq("in") || ideq("of")){
			op := cur().s;
			if(op == "in")
				perr = "SyntaxError: using declaration not allowed in for-in";
			if(vn0.n != 1)
				perr = "SyntaxError: multiple lexical bindings in for-" + op;
			if(vn0.n == 1 && vn0.kids[0].b != nil)
				perr = "SyntaxError: initializer in for-" + op;
			if(uk == 2)
				n.fa = 1;
			tp++;
			if(op == "of")
				n.b = parseAssign();
			else
				n.b = parseExpr();
			expectp(")");
			n.d = rejectFuncStmt(parseSingleStmt());
			if(perr == "" && n.d == nil)
				perr = "SyntaxError: expected statement";
			if(perr == "")
				perr = forLexConflict(n.a, n.d);
			n.s = op;
			n.k = NK_FORIN;
			return n;
		}
		if(n.fa != 0){
			perr = "SyntaxError: for-await requires 'of'";
			return n;
		}
		for(ui := 0; ui < vn0.n; ui++)
			if(vn0.kids[ui] != nil &&
			   vn0.kids[ui].b == nil)
				perr = "SyntaxError: missing initializer in for declaration";
	}else if(punc(";")){
		;
	}else if(ideq("var") || ideq("const") ||
	   (ideq("let") && tp + 1 < ntok &&
	    ((tokkind(tp+1) == TK_ID &&
	      tokstr(tp+1) != "in" && tokstr(tp+1) != "of") ||
	     (tokkind(tp+1) == TK_PUNC &&
	      (tokstr(tp+1) == "[" || tokstr(tp+1) == "{"))))){
		# parse a single declarator but keep it as a declaration node
		k := cur().s;
		tp++;
		noin = 1;
		hasinit := 0;
		missinit := 0;
		seenfor: array of string = nil;
		vn := mknode(NK_VAR);
		vn.s = k;
		vn.kids = nil;
		vn.n = 0;
		for(;;){
			if(punc("[") || punc("{")){
				pat := parseBindingPattern();
				if(perr != "") return n;
				pns := patAllNames(nil, pat);
				for(pi := 0; pi < len pns; pi++){
					if(k != "var" &&
					   namein(seenfor, len seenfor,
						pns[pi]) != 0){
						perr = "SyntaxError: duplicate lexical binding";
						return n;
					}
					seenfor = addname(seenfor,
						len seenfor, pns[pi]);
				}
				d := mknode(NK_DECL);
				d.s = "";
				d.a = pat;
				if(eatp("=")){
					d.b = parseAssign();
					hasinit = 1;
				}else
					missinit = 1;
				vn.kids = listadd(vn.kids, vn.n, d);
				vn.n++;
				if(!eatp(","))
					break;
				continue;
			}
			name := expectid();
			if(kwd(name))
				perr = "SyntaxError: reserved word as identifier";
			if(k != "var" && name == "let")
				perr = "SyntaxError: reserved word as identifier";
			if(k != "var" &&
			   namein(seenfor, len seenfor, name) != 0){
				perr = "SyntaxError: duplicate lexical binding";
				return n;
			}
			seenfor = addname(seenfor, len seenfor, name);
			d := mknode(NK_DECL);
			d.s = name;
			d.a = mkid(name);
			if(eatp("=")){
				d.b = parseAssign();
				hasinit = 1;
			}else if(k == "const")
				missinit = 1;
			vn.kids = listadd(vn.kids, vn.n, d);
			vn.n++;
			if(!eatp(",")) break;
		}
		n.a = vn;
		noin = oldno;
		if(ideq("in") || ideq("of")){
			op := cur().s;
			if(hasinit != 0 && (op == "of" || k != "var"))
				perr = "SyntaxError: initializer in for-" + op;
			if(hasinit != 0 && op == "in" && k == "var")
				for(fpi := 0; fpi < vn.n; fpi++)
					if(vn.kids[fpi] != nil &&
					   vn.kids[fpi].a != nil &&
					   (vn.kids[fpi].a.k == NK_ARRAY ||
					    vn.kids[fpi].a.k == NK_OBJECT) &&
					   vn.kids[fpi].b != nil)
						perr = "SyntaxError: initializer in for-in";
			if(k != "var" && vn.n > 1)
				perr = "SyntaxError: multiple lexical bindings in for-" + op;
			if(n.fa != 0 && op != "of")
				perr = "SyntaxError: for-await requires 'of'";
			tp++;
			if(op == "of")
				n.b = parseAssign();
			else
				n.b = parseExpr();
			expectp(")");
			n.d = rejectFuncStmt(parseSingleStmt());
			if(perr == "" && n.d == nil)
				perr = "SyntaxError: expected statement";
			if(perr == "")
				perr = forLexConflict(n.a, n.d);
			n.s = op;
			n.k = NK_FORIN;
			return n;
		}
		if(n.fa != 0){
			perr = "SyntaxError: for-await requires 'of'";
			return n;
		}
		if(missinit != 0){
			perr = "SyntaxError: missing initializer in for declaration";
			return n;
		}
	}else{
		noin = 1;
		e := parseExpr();
		noin = oldno;
		if(ideq("in") || ideq("of")){
			op := cur().s;
			if(op == "of" && e != nil && e.k == NK_ASSIGN)
				perr = "SyntaxError: invalid for-of left side";
			if(isprivident(e) != 0)
				perr = "SyntaxError: invalid for-in/of left side";
			if(e != nil && (e.k == NK_ARRAY ||
			   e.k == NK_OBJECT)){
				if(!toPat(e))
					perr = "SyntaxError: invalid for-in/of left side";
			}else if(e != nil && e.k != NK_IDENT &&
			   e.k != NK_MEMBER && e.k != NK_INDEX &&
			   e.k != NK_PRIVMEMBER && e.k != NK_CALL)
				perr = "SyntaxError: invalid for-in/of left side";
			if(op == "of" && n.fa == 0 && e != nil &&
			   e.paren == 0 && e.k == NK_IDENT &&
			   ((e.s == "async" && e.esc == 0) ||
			    e.s == "let"))
				perr = "SyntaxError: invalid for-of left side";
			if(n.fa != 0 && op != "of")
				perr = "SyntaxError: for-await requires 'of'";
			tp++;
			if(op == "of")
				n.b = parseAssign();
			else
				n.b = parseExpr();
			expectp(")");
			n.d = rejectFuncStmt(parseSingleStmt());
			if(perr == "" && n.d == nil)
				perr = "SyntaxError: expected statement";
			n.a = e;
			n.s = op;
			n.k = NK_FORIN;
			return n;
		}
		if(n.fa != 0){
			perr = "SyntaxError: for-await requires 'of'";
			return n;
		}
		n.a = e;
	}
	if(n.fa != 0){
		perr = "SyntaxError: for-await requires 'of'";
		return n;
	}
	expectp(";");
	if(!punc(";"))
		n.b = parseExpr();
	expectp(";");
	if(!punc(")"))
		n.c = parseExpr();
	expectp(")");
	n.d = rejectFuncStmt(parseSingleStmt());
	if(perr == "" && n.d == nil)
		perr = "SyntaxError: expected statement";
	if(perr == "")
		perr = forLexConflict(n.a, n.d);
	return n;
}

parseReturn(): ref Node
{
	tp++;
	n := mknode(NK_RETURN);
	if(staticdepth > 0)
		perr = "SyntaxError: return not in function";
	if(!punc(";") && !punc("}") && tokkind(tp) != TK_EOF && toknlget(tp) == 0)
		n.a = parseExpr();
	semi();
	return n;
}

parseBreakCont(s: string): ref Node
{
	tp++;
	n := mknode(NK_BREAK);
	if(s == "continue") n.k = NK_CONTINUE;
	if(cur().k == TK_ID && !punc(";") &&
	   toknlget(tp) == 0){
		n.s = cur().s;
		tp++;
	}
	semi();
	return n;
}

parseThrow(): ref Node
{
	tp++;
	n := mknode(NK_THROW);
	if(tp >= ntok || toknlget(tp) != 0){
		perr = "SyntaxError: newline after throw";
		return n;
	}
	n.a = parseExpr();
	semi();
	return n;
}

parseTry(): ref Node
{
	tp++;
	n := mknode(NK_TRY);
	n.a = parseBlock();
	if(ideq("catch")){
		tp++;
		if(eatp("(")){
			if(punc("[") || punc("{")){
				id := len catchStart;
				nk := array[id + 1] of int;
				for(i := 0; i < id; i++)
					nk[i] = catchStart[i];
				nk[id] = len catchOrig;
				catchStart = nk;
				nn := array[id + 1] of int;
				for(i = 0; i < id; i++)
					nn[i] = catchN[i];
				nn[id] = 0;
				catchN = nn;
				n.d = parseBindingPattern();
				renameCatchPat(n.d, id);
				n.iv = id;
			}else{
				orig := expectid();
				if(kwd(orig) ||
				   (orig == "await" &&
				    (asyncparse > 0 || staticdepth > 0 || moduleparse > 0)))
					perr = "SyntaxError: reserved word as identifier";
				# the catch parameter is block-scoped: keep it in a
				# hidden local and alias the name inside the block
				n.s = "$ce" + sys->sprint("%d", ncatch);
				ncatch++;
				n.d = mkid(orig);
			}
			expectp(")");
		}
		n.b = parseBlock();
	}
	if(ideq("finally")){
		tp++;
		n.c = parseBlock();
	}
	return n;
}

parseSwitch(): ref Node
{
	tp++;
	expectp("(");
	n := mknode(NK_SWITCH);
	n.a = parseExpr();
	expectp(")");
	expectp("{");
	olduse := usingok;
	usingok = 0;
	hasdef := 0;
	n.kids = nil;
	n.n = 0;
	for(;;){
		if(eatp("}")) break;
		c := mknode(NK_CASE);
		if(ideq("case")){
			tp++;
			c.a = parseExpr();
			expectp(":");
		}else if(ideq("default")){
			if(hasdef != 0){
				perr = "SyntaxError: duplicate default clause";
				break;
			}
			hasdef = 1;
			tp++;
			expectp(":");
		}else{
			perr = "expected case";
			break;
		}
		c.kids = nil;
		c.n = 0;
		while(perr == "" && tp < ntok && !punc("}") &&
		      !ideq("case") && !ideq("default")){
			oldtp := tp;
			s := parseStatement();
			if(s != nil){
				c.kids = listadd(c.kids, c.n, s);
				c.n++;
			}
			if(tp == oldtp && perr == "")
				break;
		}
		if(perr != "")
			break;
		n.kids = listadd(n.kids, n.n, c);
		n.n++;
	}
	usingok = olduse;
	return n;
}

parseExpr(): ref Node
{
	e := parseAssign();
	if(e == nil) return nil;
	if(!punc(","))
		return e;
	n := mknode(NK_SEQ);
	n.kids = nil;
	n.n = 0;
	ce := e;
	for(; punc(",");){
		tp++;
		next := parseAssign();
		n.kids = listadd(n.kids, n.n, ce);
		n.n++;
		ce = next;
	}
	n.kids = listadd(n.kids, n.n, ce);
	n.n++;
	return n;
}

assignop(s: string): int
{
	return s == "=" || s == "+=" || s == "-=" || s == "*=" || s == "/=" ||
		s == "%=" || s == "**=" || s == "<<=" || s == ">>=" ||
		s == ">>>=" || s == "&=" || s == "|=" || s == "^=" ||
		s == "&&=" || s == "||=" || s == "??=";
}

mkarrow(params: array of ref Node, np: int, body: ref Node,
        isexpr: int): ref Node
{
	for(i := 0; i < np; i++)
		for(j := i + 1; j < np; j++)
			if(params[i].s == params[j].s)
				perr = "SyntaxError: duplicate arrow parameter";
	n := mknode(NK_ARROW);
	n.kids = params;
	n.n = np;
	n.a = body;
	if(isexpr != 0)
		n.s = "expr";
	else
		n.s = "block";
	return n;
}

parseAssign(): ref Node
{
	astart := tokp0get(tp);
	left := parseConditional();
	if(left == nil || perr != "") return left;
	if(punc("=>")){
		if(toknlget(tp) != 0)
			perr = "SyntaxError: line terminator before =>";
		tp++;
		params: array of ref Node = nil;
		if((left.k == NK_ARRAY || left.k == NK_OBJECT) &&
		   toPat(left)){
			syn := mkid("$parg0");
			syn.a = left;
			params = listadd(params, 0, syn);
		}else if(left.k != NK_IDENT){
			perr = "invalid arrow parameter";
			return left;
		}else
			params = listadd(params, 0, left);
		body: ref Node;
		isexpr := 1;
		oldsta := staticdepth;
		staticdepth = 0;
		if(punc("{")){
			isexpr = 0;
			body = parseBlock();
			if(body != nil)
				body.fb = 1;
		}else
			body = parseAssign();
		staticdepth = oldsta;
		arx := mkarrow(params, 1, body, isexpr);
		if(tp > 0 && tp - 1 < ntok && astart <= tokp1get(tp-1))
			arx.src = srcs[astart:tokp1get(tp-1)];
		return arx;
	}
	if(punc("?") || !(cur().k == TK_PUNC && assignop(cur().s)))
		return left;
	op := cur().s;
	tp++;
	right := parseAssign();
	n := mknode(NK_ASSIGN);
	n.s = op;
	n.a = left;
	n.b = right;
	if(op == "=" && (left.k == NK_ARRAY || left.k == NK_OBJECT)){
		# an array/object literal on the left of = is a pattern
		if(!toPat(left)){
			perr = "SyntaxError: invalid assignment target";
			return n;
		}
		n.iv = 1;
	}else if(left.k != NK_IDENT && left.k != NK_MEMBER &&
	   left.k != NK_INDEX && left.k != NK_PRIVMEMBER &&
	   left.k != NK_CALL){
		perr = "SyntaxError: invalid assignment target";
	}else if(left.opt != 0 || left.optany != 0){
		perr = "SyntaxError: invalid assignment target";
	}
	return n;
}

parseConditional(): ref Node
{
	c := parseBinary(1);
	if(c == nil || !punc("?")) return c;
	tp++;
	n := mknode(NK_COND);
	n.a = c;
	oldnoinc := noin;
	noin = 0;
	n.b = parseAssign();
	noin = oldnoinc;
	expectp(":");
	n.c = parseAssign();
	return n;
}

prec(s: string): int
{
	if(s == "||" || s == "??") return 1;
	if(s == "&&") return 2;
	if(s == "|") return 3;
	if(s == "^") return 4;
	if(s == "&") return 5;
	if(s == "==" || s == "!=" || s == "===" || s == "!==") return 6;
	if(s == "<" || s == ">" || s == "<=" || s == ">=" ||
	   s == "in" || s == "instanceof") return 7;
	if(s == "<<" || s == ">>" || s == ">>>") return 8;
	if(s == "+" || s == "-") return 9;
	if(s == "*" || s == "/" || s == "%") return 10;
	if(s == "**") return 11;
	return 0;
}

isprivident(n: ref Node): int
{
	if(n == nil || n.k != NK_IDENT || len n.s < 1)
		return 0;
	return n.s[0] == '#';
}

hasprivident(n: ref Node): int
{
	if(n == nil)
		return 0;
	if(isprivident(n) != 0)
		return 1;
	if(hasprivident(n.a) != 0 || hasprivident(n.b) != 0)
		return 1;
	if(hasprivident(n.c) != 0 || hasprivident(n.d) != 0)
		return 1;
	if(n.kids != nil)
		for(i := 0; i < len n.kids; i++)
			if(hasprivident(n.kids[i]) != 0)
				return 1;
	return 0;
}

parseBinary(minp: int): ref Node
{
	savedny := noyield;
	if(minp == 1)
		noyield = 0;
	left := parseUnary();
	noyield = savedny;
	if(left == nil) return nil;
	for(;;){
		if(left.k == NK_YIELD && left.a == nil &&
		   left.paren == 0)
			break;
		if(cur().k != TK_PUNC && cur().k != TK_ID) break;
		op := cur().s;
		if(op == "in" && noin != 0) break;
		p := prec(op);
		if(p < minp || p == 0) break;
		if(op == "**" && left.paren == 0 &&
		   (left.k == NK_UN || left.k == NK_AWAIT))
			perr = "SyntaxError: unary operand in exponentiation";
		tp++;
		right: ref Node;
		savedny2 := noyield;
		noyield = 1;
		if(op == "**")
			right = parseBinary(p);
		else
			right = parseBinary(p + 1);
		noyield = savedny2;
		if(op == "in"){
			if(isprivident(left) == 0 &&
			   hasprivident(left) != 0)
				perr = "SyntaxError: invalid private name use";
			if(hasprivident(right) != 0)
				perr = "SyntaxError: invalid private name use";
			if(isprivident(left) != 0 && right != nil &&
			   right.paren == 0 &&
			   right.k == NK_ARROW)
				perr = "SyntaxError: invalid private name use";
		}else if(hasprivident(left) != 0 ||
			 hasprivident(right) != 0)
			perr = "SyntaxError: invalid private name use";
		if(op == "??"){
			if((left.paren == 0 && left.k == NK_LOGIC &&
			    (left.s == "||" || left.s == "&&")) ||
			   (right.paren == 0 && right.k == NK_LOGIC &&
			    (right.s == "||" || right.s == "&&")))
				perr = "SyntaxError: cannot mix ?? with || or &&";
		}else if(op == "||" || op == "&&"){
			if((left.paren == 0 && left.k == NK_LOGIC &&
			    left.s == "??") ||
			   (right.paren == 0 && right.k == NK_LOGIC &&
			    right.s == "??"))
				perr = "SyntaxError: cannot mix ?? with || or &&";
		}
		n := mknode(NK_BIN);
		n.s = op;
		n.a = left;
		n.b = right;
		if(op == "&&" || op == "||" || op == "??")
			n.k = NK_LOGIC;
		left = n;
	}
	return left;
}

parseUnary(): ref Node
{
	t := cur();
	if(t.k == TK_ID && t.s == "yield" && t.esc == 0 &&
	   genparse > 0){
		if(noyield != 0){
			perr = "SyntaxError: unexpected yield";
			return mkid("yield");
		}
		if(inparams != 0)
			perr = "SyntaxError: YieldExpression not permitted";
		tp++;
		n := mknode(NK_YIELD);
		if(punc("*") && toknlget(tp) == 0){
			tp++;
			n.iv = 1;
			n.a = parseAssign();
		}else if(punc(";") || punc("}") || punc(")") ||
			punc(",") || punc("]") || punc(":") ||
			cur().k == TK_EOF || cur().k == TK_TMPL ||
			cur().nl != 0)
			n.a = nil;
		else
			n.a = parseAssign();
		return n;
	}
	if(t.k == TK_ID && t.s == "await" && t.esc == 0 &&
	   asyncparse > 0){
		if(inparams != 0)
			perr = "SyntaxError: AwaitExpression not permitted";
		tp++;
		n := mknode(NK_AWAIT);
		oldnya := noyield;
		noyield = 1;
		n.a = parseUnary();
		noyield = oldnya;
		return n;
	}
	if(t.k == TK_PUNC && (t.s == "+" || t.s == "-" || t.s == "!" ||
	   t.s == "~" || t.s == "++" || t.s == "--")){
		op := t.s;
		tp++;
		if(op == "++" || op == "--"){
			n := mknode(NK_PRE);
			n.s = op;
			oldnyp := noyield;
			noyield = 1;
			n.a = parseUnary();
			noyield = oldnyp;
			if(n.a != nil &&
			   (n.a.opt != 0 || n.a.optany != 0))
				perr = "SyntaxError: invalid update target";
			return n;
		}
		n := mknode(NK_UN);
		n.s = op;
		oldnyu := noyield;
		noyield = 1;
		n.a = parseUnary();
		noyield = oldnyu;
		return n;
	}
	if(t.k == TK_ID && t.esc == 0 &&
	   (t.s == "typeof" || t.s == "void" || t.s == "delete")){
		op := t.s;
		tp++;
		n := mknode(NK_UN);
		n.s = op;
		oldnyk := noyield;
		noyield = 1;
		n.a = parseUnary();
		noyield = oldnyk;
		return n;
	}
	if(t.k == TK_ID && t.s == "new" && t.esc == 0){
		n: ref Node;
		ctor: ref Node;
		tp++;
		if(punc(".") && tp + 1 < ntok &&
		   tokstr(tp+1) == "target" && tokescget(tp+1) == 0){
			if((evallow & EV_NEWTARGET) == 0)
				perr = "SyntaxError: new.target not allowed";
			tp += 2;
			return parsePostfix(mknode(NK_NEWTARGET));
		}
		n = mknode(NK_NEW);
		if(cur().k == TK_ID && cur().s == "new")
			ctor = parseUnary();
		else
			ctor = parsePrimary();
		if(ctor != nil && ctor.paren == 0 &&
		   ctor.k == NK_DIMPORT)
			perr = "SyntaxError: import expression cannot be constructed";
		# constructor expression: member accesses but not calls
		for(;;){
			if(ctor == nil)
				break;
			if(cur().k == TK_TMPL && (cur().iv & 2) == 0){
				ctor = parseTaggedTemplate(ctor);
				continue;
			}
			if(punc(".")){
				tp++;
				if(punc("#")){
					tp++;
					nm := privname();
					if(classdepth == 0 &&
					   evalprivhas("#" + nm) == 0)
						perr = "SyntaxError: private name outside class";
					pm := mknode(NK_PRIVMEMBER);
					pm.a = ctor;
					pm.s = "#" + nm;
					ctor = pm;
					continue;
				}
				name := expectid();
				mm := mknode(NK_MEMBER);
				mm.a = ctor;
				mm.s = name;
				ctor = mm;
				continue;
			}
			if(punc("[")){
				tp++;
				ix := mknode(NK_INDEX);
				ix.a = ctor;
				spi := noin;
				noin = 0;
				ix.b = parseExpr();
				noin = spi;
				expectp("]");
				ctor = ix;
				continue;
			}
			break;
		}
		if(punc("?.")){
			perr = "SyntaxError: optional chain on new";
			return n;
		}
		n.a = ctor;
		if(punc("(")){
			tp++;
			n.kids = nil;
			n.n = 0;
			spc := noin;
			noin = 0;
			while(perr == "" && tp < ntok && !punc(")")){
				if(punc("...")){
					tp++;
					sv := parseAssign();
					sp := mknode(NK_SPREAD);
					sp.a = sv;
					nodeadd(n, sp);
				}else{
					arg := parseAssign();
					nodeadd(n, arg);
				}
				if(!eatp(",")) break;
			}
			expectp(")");
			if(n.kids != nil)
				n.kids = n.kids[0:n.n];
			noin = spc;
		}
		return parsePostfix(n);
	}
	e := parsePrimary();
	return parsePostfix(e);
}

chainopt(e: ref Node): int
{
	if(e == nil || e.paren != 0)
		return 0;
	return e.opt;
}

anyopt(e: ref Node): int
{
	if(e == nil)
		return 0;
	if(e.opt != 0 || e.optany != 0)
		return 1;
	return 0;
}

parseImportCallArgs(n: ref Node)
{
	expectp("(");
	if(punc(")")){
		perr = "SyntaxError: missing import argument";
		return;
	}
	sno := noin;
	noin = 0;
	n.a = parseAssign();
	if(eatp(",")){
		if(!punc(")")){
			n.b = parseAssign();
			if(eatp(",") && !punc(")"))
				perr = "SyntaxError: expected ')'";
		}
	}
	noin = sno;
	expectp(")");
}

parseTaggedTemplate(e: ref Node): ref Node
{
	if(chainopt(e) != 0)
		perr = "SyntaxError: tagged template with optional chain";
	tn := mknode(NK_CALL);
	tn.a = e;
	tn.gl = 1;
	tn.kids = nil;
	tn.n = 0;
	arr := mknode(NK_ARRAY);
	arr.kids = nil;
	arr.n = 0;
	rarr := mknode(NK_ARRAY);
	rarr.kids = nil;
	rarr.n = 0;
	subs: array of ref Node = nil;
	ns := 0;
	for(;;){
		tt := cur();
		if(tt.k != TK_TMPL){
			perr = "SyntaxError: expected template";
			break;
		}
		tp++;
		if((tt.iv & 4) != 0)
			arr.kids = listadd(arr.kids, arr.n, mknode(NK_VOID));
		else
			arr.kids = listadd(arr.kids, arr.n, mkstrn(tt.s));
		arr.n++;
		rarr.kids = listadd(rarr.kids, rarr.n, mkstrn(tt.raw));
		rarr.n++;
		if((tt.iv & 1) == 0)
			break;
		ex := parseExpr();
		if(perr != "")
			break;
		subs = listadd(subs, ns, ex);
		ns++;
	}
	tmpln := mknode(NK_TMPL);
	tmpln.a = arr;
	tmpln.b = rarr;
	tmplsite++;
	tmpln.iv = tmplsite;
	tn.kids = listadd(nil, 0, tmpln);
	for(si := 0; si < ns; si++)
		tn.kids = listadd(tn.kids, si + 1, subs[si]);
	tn.n = ns + 1;
	return tn;
}

parsePostfix(e: ref Node): ref Node
{
	if(e != nil && e.k == NK_ARROW && e.paren == 0)
		return e;
	for(;;){
		if(e == nil) return e;
		if(cur().k == TK_TMPL && (cur().iv & 2) == 0){
			e = parseTaggedTemplate(e);
			continue;
		}
		if(punc(".") || punc("?.")){
			isopt := 0;
			if(punc("?.")){
				isopt = 1;
				if(e.k == NK_SUPER)
					perr = "SyntaxError: optional chain on super";
			}
			tp++;
			if(isopt != 0 && punc("[")){
				tp++;
				n := mknode(NK_INDEX);
				n.a = e;
				n.opt = chainopt(e) | 1;
				n.ohere = 1;
				n.optany = anyopt(e) | 1;
				spi := noin;
				noin = 0;
				n.b = parseExpr();
				noin = spi;
				expectp("]");
				e = n;
				continue;
			}
			if(isopt != 0 && punc("(")){
				tp++;
				n := mknode(NK_CALL);
				n.a = e;
				n.opt = chainopt(e) | 1;
				n.ohere = 1;
				n.optany = anyopt(e) | 1;
				n.kids = nil;
				n.n = 0;
				spc := noin;
				noin = 0;
				while(perr == "" && tp < ntok &&
				   !punc(")")){
					if(punc("...")){
						tp++;
						sv := parseAssign();
						sp := mknode(NK_SPREAD);
						sp.a = sv;
						nodeadd(n, sp);
					}else{
						arg := parseAssign();
						nodeadd(n, arg);
					}
					if(!eatp(","))
						break;
				}
				expectp(")");
				if(n.kids != nil)
					n.kids = n.kids[0:n.n];
				noin = spc;
				e = n;
				continue;
			}
			if(punc("#")){
				tp++;
				nm := privname();
				if(classdepth == 0 &&
				   evalprivhas("#" + nm) == 0)
					perr = "SyntaxError: private name outside class";
				n := mknode(NK_PRIVMEMBER);
				n.a = e;
				n.s = "#" + nm;
				n.opt = chainopt(e) | isopt;
				n.ohere = isopt;
				n.optany = anyopt(e) | isopt;
				e = n;
				continue;
			}
			name := expectid();
			n := mknode(NK_MEMBER);
			n.a = e;
			n.s = name;
			n.opt = chainopt(e) | isopt;
			n.ohere = isopt;
			n.optany = anyopt(e) | isopt;
			e = n;
			continue;
		}
		if(punc("[")){
			tp++;
			n := mknode(NK_INDEX);
			n.a = e;
			n.opt = chainopt(e);
			n.ohere = 0;
			n.optany = anyopt(e);
			spi := noin;
			noin = 0;
			n.b = parseExpr();
			noin = spi;
			expectp("]");
			e = n;
			continue;
		}
		if(punc("(")){
			if(e != nil && e.k == NK_SUPER &&
			   ((evallow & EV_SUPERCALL) == 0 || inparams != 0))
				perr = "SyntaxError: super call not allowed";
			tp++;
			n := mknode(NK_CALL);
			n.a = e;
			n.opt = chainopt(e);
			n.ohere = 0;
			n.optany = anyopt(e);
			n.kids = nil;
			n.n = 0;
			spc := noin;
			noin = 0;
			while(perr == "" && tp < ntok && !punc(")")){
				if(punc("...")){
					tp++;
					sv := parseAssign();
					sp := mknode(NK_SPREAD);
					sp.a = sv;
					nodeadd(n, sp);
				}else{
					arg := parseAssign();
					nodeadd(n, arg);
				}
				if(!eatp(",")) break;
			}
			expectp(")");
			if(n.kids != nil)
				n.kids = n.kids[0:n.n];
			noin = spc;
			e = n;
			continue;
		}
		if((punc("++") || punc("--")) && toknlget(tp) == 0){
			if(e.opt != 0 || e.optany != 0)
				perr = "SyntaxError: invalid update target";
			n := mknode(NK_POST);
			n.s = cur().s;
			n.a = e;
			tp++;
			e = n;
			continue;
		}
		break;
	}
	return e;
}

propkeytok(t: Tok): int
{
	return t.k == TK_ID || t.k == TK_STR || t.k == TK_NUM ||
		t.k == TK_BIG ||
		(t.k == TK_PUNC && t.s == "[");
}

parsePrimary(): ref Node
{
	t := cur();
	if(punc("@")){
		parseDecorators();
		if(perr != "")
			return nil;
		if(!ideq("class")){
			perr = "SyntaxError: class expected after decorator";
			return nil;
		}
		return parseClass();
	}
	if(t.k == TK_NUM){
		tp++;
		n := mknum(t.iv, t.rv);
		n.s = t.s;
		return n;
	}
	if(t.k == TK_BIG){
		tp++;
		n := mknode(NK_NUM);
		n.s = t.s;
		n.n = 2;
		return n;
	}
	if(t.k == TK_STR){
		tp++;
		n := mkstrn(t.s);
		n.iv = t.iv;
		return n;
	}
	if(t.k == TK_REG){
		tp++;
		n := mknode(NK_REGEX);
		n.s = t.s;
		n.iv = t.iv;
		return n;
	}
	if(t.k == TK_TMPL){
		tp++;
		res := mkstrn(t.s);
		if((t.iv & 4) != 0)
			perr = "SyntaxError: invalid template escape";
		if((t.iv & 1) == 0)
			return res;
		for(;;){
			ex := parseExpr();
			if(perr != "")
				return res;
			tc := mknode(NK_CALL);
			tc.a = mkid(" <tostr>");
			tc.kids = listadd(nil, 0, ex);
			tc.n = 1;
			bn := mknode(NK_BIN);
			bn.s = "+";
			bn.a = res;
			bn.b = tc;
			res = bn;
			ct := cur();
			if(ct.k != TK_TMPL){
				perr = "expected template continuation";
				return res;
			}
			tp++;
			if((ct.iv & 4) != 0)
				perr = "SyntaxError: invalid template escape";
			cn := mknode(NK_BIN);
			cn.s = "+";
			cn.a = res;
			cn.b = mkstrn(ct.s);
			res = cn;
			if((ct.iv & 1) == 0)
				return res;
		}
	}
	if(t.k == TK_ID){
		if(t.esc != 0 && kwd(t.s) != 0){
			perr = "SyntaxError: reserved word as identifier";
			return mkid(t.s);
		}
		if(t.esc != 0 && t.s == "await" &&
		   (asyncparse > 0 || moduleparse > 0 ||
		    staticdepth > 0))
			perr = "SyntaxError: escaped reserved word";
		if(t.esc != 0 && t.s == "yield" && genparse > 0)
			perr = "SyntaxError: escaped reserved word";
		if(t.s == "arguments" && noarguments != 0)
			perr = "SyntaxError: arguments not allowed in class field";
		if(t.s == "await" && (asyncparse > 0 ||
		   staticdepth > 0 || moduleparse > 0)){
			perr = "SyntaxError: await is not allowed";
			return mkid(t.s);
		}
		if(t.s == "this"){ tp++; return mknode(NK_THIS); }
		if(t.s == "null"){ tp++; return mknode(NK_NULL); }
		if(t.s == "true"){ tp++; return mknode(NK_TRUE); }
		if(t.s == "false"){ tp++; return mknode(NK_FALSE); }
		if(t.s == "class")
			return parseClass();
		if(t.s == "super"){
			if((evallow & (EV_SUPERPROP | EV_SUPERCALL)) == 0)
				perr = "SyntaxError: super not allowed";
			tp++;
			return mknode(NK_SUPER);
		}
		if(t.s == "import"){
			if(tp + 1 < ntok && tokkind(tp+1) == TK_PUNC &&
			   tokstr(tp+1) == "."){
				tp += 2;
				if(ideq("meta")){
					tp++;
					if(moduleparse == 0)
						perr = "SyntaxError: import.meta outside module";
					return mknode(NK_IMPORTMETA);
				}
				if(ideq("defer") || ideq("source")){
					ph := 1;
					if(ideq("source"))
						ph = 2;
					tp++;
					n := mknode(NK_DIMPORT);
					n.iv = ph;
					parseImportCallArgs(n);
					return n;
				}
				perr = "SyntaxError: expected 'meta'";
				return mknode(NK_IMPORTMETA);
			}
			tp++;
			n := mknode(NK_DIMPORT);
			parseImportCallArgs(n);
			return n;
		}
		if(t.s == "function")
			return parseFunctionExpr(0);
		if(t.s == "async" && t.esc == 0 && tp + 1 < ntok &&
		   tokstr(tp+1) == "function" &&
		   tokescget(tp+1) == 0 && toknlget(tp+1) == 0){
			tp++;
			return parseFunctionExpr(1);
		}
		if(t.s == "async" && t.esc == 0 && tp + 1 < ntok &&
		   toknlget(tp+1) == 0 &&
		   (tokstr(tp+1) == "(" ||
		    (tokkind(tp+1) == TK_ID && tokstr(tp+1) != "await"))){
			as0 := tokp0get(tp);
			savea := tp;
			savda := perr;
			tp++;
			if(punc("(")){
				tp++;
				oldasp2 := asyncparse;
				oldinp2 := inparams;
				asyncparse = 1;
				inparams = 1;
				(nilp4, aparams) := parseParams();
				asyncparse = oldasp2;
				inparams = oldinp2;
				if(perr == "" && punc("=>")){
					if(toknlget(tp) != 0)
						perr = "SyntaxError: line terminator before =>";
					tp++;
					aexpr := 1;
					abody: ref Node;
					oldasp3 := asyncparse;
					oldinp3 := inparams;
					oldstat3 := staticdepth;
					asyncparse = 1;
					inparams = 0;
					staticdepth = 0;
					if(punc("{")){
						aexpr = 0;
						abody = parseBlock();
						if(abody != nil)
							abody.fb = 1;
					}else
						abody = parseAssign();
					asyncparse = oldasp3;
					inparams = oldinp3;
					staticdepth = oldstat3;
					ar := mkarrow(aparams,
						len aparams, abody, aexpr);
					ar.iv = ar.iv | F_ASYNC;
					if(tp > 0 && tp - 1 < ntok &&
					   as0 <= tokp1get(tp-1))
						ar.src = srcs[as0:tokp1get(tp-1)];
					return ar;
				}
			}else if(cur().k == TK_ID && cur().s != "await" &&
			   tp + 1 < ntok && tokstr(tp+1) == "=>"){
				aparams2 := listadd(nil, 0, mkid(cur().s));
				tp += 2;
				aexpr2 := 1;
				abody2: ref Node;
				oldasp4 := asyncparse;
				oldinp4 := inparams;
				oldstat4 := staticdepth;
				asyncparse = 1;
				inparams = 0;
				staticdepth = 0;
				if(punc("{")){
					aexpr2 = 0;
					abody2 = parseBlock();
					if(abody2 != nil)
						abody2.fb = 1;
				}else
					abody2 = parseAssign();
				asyncparse = oldasp4;
				inparams = oldinp4;
				staticdepth = oldstat4;
				ar2 := mkarrow(aparams2, 1, abody2,
					aexpr2);
				ar2.iv = ar2.iv | F_ASYNC;
				if(tp > 0 && tp - 1 < ntok &&
				   as0 <= tokp1get(tp-1))
					ar2.src = srcs[as0:tokp1get(tp-1)];
				return ar2;
			}
			tp = savea;
			perr = savda;
		}
		if(t.s == "arguments" && evalinit != 0)
			perr = "SyntaxError: arguments not allowed here";
		if(kwd(t.s) != 0)
			perr = "SyntaxError: reserved word as identifier";
		tp++;
		idn := mkid(t.s);
		idn.esc = t.esc;
		return idn;
	}
	if(punc("#")){
		tp++;
		nm := privname();
		if(classdepth == 0 && evalprivhas("#" + nm) == 0)
			perr = "SyntaxError: private name outside class";
		id := mknode(NK_IDENT);
		id.s = "#" + nm;
		if(!ideq("in"))
			perr = "SyntaxError: private name must be followed by in";
		return id;
	}
	if(punc("(")){
		# look ahead for an arrow parameter list
		save := tp;
		savd := perr;
		oldinpl := inparams;
		oldstatl := staticdepth;
		tp++;
		inparams = 1;
		(nilp3, params) := parseParams();
		inparams = oldinpl;
		if(perr == "" && punc("=>")){
			if(toknlget(tp) != 0)
				perr = "SyntaxError: line terminator before =>";
			tp++;
			isexpr := 1;
			body: ref Node;
			oldstatb := staticdepth;
			staticdepth = 0;
			if(punc("{")){
				isexpr = 0;
				body = parseBlock();
				if(body != nil)
					body.fb = 1;
			}else
				body = parseAssign();
			staticdepth = oldstatb;
			staticdepth = oldstatl;
			arp := mkarrow(params, len params, body, isexpr);
			if(tp > 0 && tp - 1 < ntok &&
			   tokp0get(save) <= tokp1get(tp-1))
				arp.src = srcs[tokp0get(save):tokp1get(tp-1)];
			return arp;
		}
		staticdepth = oldstatl;
		tp = save;
		perr = savd;
		tp++;
		snp := noin;
		noin = 0;
		e := parseExpr();
		noin = snp;
		expectp(")");
		if(e != nil){
			e.paren = 1;
			if(e.opt != 0)
				e.optany = 1;
		}
		return e;
	}
	if(punc("[")){
		sna := noin;
		noin = 0;
		tp++;
		n := mknode(NK_ARRAY);
		n.kids = nil;
		n.n = 0;
		while(perr == "" && tp < ntok && !punc("]")){
			if(punc(",")){
				nodeadd(n, nil);
				tp++;
				continue;
			}
			if(punc("...")){
				tp++;
				sv := parseAssign();
				sp := mknode(NK_SPREAD);
				sp.a = sv;
				nodeadd(n, sp);
			}else{
				e := parseAssign();
				nodeadd(n, e);
			}
			if(!eatp(","))
				break;
			if(n.n > 0 && n.kids[n.n-1].k == NK_SPREAD)
				n.kids[n.n-1].gl = 1;
		}
		expectp("]");
		if(n.kids != nil)
			n.kids = n.kids[0:n.n];
		noin = sna;
		return n;
	}
	if(punc("{")){
		sno := noin;
		noin = 0;
		tp++;
		n := mknode(NK_OBJECT);
		n.kids = nil;
		n.n = 0;
		hasproto := 0;
		while(perr == "" && tp < ntok && !punc("}")){
			if(punc("...")){
				tp++;
				sp := mknode(NK_SPREAD);
				sp.a = parseAssign();
				nodeadd(n, sp);
				if(!eatp(","))
					break;
				sp.gl = 1;
				continue;
			}
			propstart := tokp0get(tp);
			computed := 0;
			kind := 0;
			gen := 0;
			asyncf := 0;
			if(ideq("async") && tp + 1 < ntok &&
			   toknlget(tp+1) == 0 &&
			   (propkeytok(tokget(tp+1)) ||
			    tokstr(tp+1) == "*")){
				tp++;
				asyncf = 1;
			}
			if((ideq("get") || ideq("set")) &&
			   tp + 1 < ntok && propkeytok(tokget(tp+1))){
				if(ideq("get"))
					kind = OF_GET;
				else
					kind = OF_SET;
				tp++;
			}
			if(punc("*")){
				tp++;
				gen = 1;
			}
			key := "";
			keyk := 0;
			kexpr: ref Node = nil;
			if(punc("[")){
				tp++;
				computed = 1;
				keyk = TK_PUNC;
				oldnoco := noin;
				noin = 0;
				kexpr = parseAssign();
				noin = oldnoco;
				expectp("]");
			}else if(cur().k == TK_ID || cur().k == TK_STR ||
			   cur().k == TK_NUM || cur().k == TK_BIG){
				keyk = cur().k;
				if(keyk == TK_NUM)
					key = numkey(cur());
				else if(keyk == TK_BIG)
					key = bigkey(cur());
				else
					key = cur().s;
				tp++;
			}else{
				perr = "expected property name";
				break;
			}
			p := mknode(NK_PROP);
			p.s = key;
			if(computed != 0)
				p.iv = p.iv | OF_COMPUTED;
			if(punc("(")){
				if(kind != 0 && (gen != 0 || asyncf != 0)){
					perr = "SyntaxError: invalid accessor";
					break;
				}
				oldevm := evallow;
				evallow = evallow | EV_NEWTARGET | EV_SUPERPROP | EV_ARGUMENTS;
				oldaspom := asyncparse;
				oldgenom := genparse;
				oldinpom := inparams;
				oldstatom := staticdepth;
				oldnaom := noarguments;
				noarguments = 0;
				staticdepth = 0;
				if(asyncf != 0)
					asyncparse = 1;
				else
					asyncparse = 0;
				if(gen != 0)
					genparse = 1;
				else
					genparse = 0;
				inparams = 1;
				expectp("(");
				(nilp2, params) := parseParams();
				inparams = 0;
				badset := kind == OF_SET &&
					(len params != 1 ||
					 (len params == 1 &&
					  (params[0].iv & 1) != 0));
				if((kind == OF_GET && len params != 0) ||
				   badset){
					asyncparse = oldaspom;
					genparse = oldgenom;
					inparams = oldinpom;
					staticdepth = oldstatom;
					noarguments = oldnaom;
					evallow = oldevm;
					perr = "SyntaxError: invalid accessor";
					break;
				}
				mbody := parseBlock();
				if(mbody != nil)
					mbody.fb = 1;
				asyncparse = oldaspom;
				genparse = oldgenom;
				inparams = oldinpom;
				staticdepth = oldstatom;
				noarguments = oldnaom;
				evallow = oldevm;
				mfn := mknode(NK_FUNC);
				mfn.s = "";
				mfn.kids = params;
				mfn.n = len params;
				mfn.a = mbody;
				if(tp > 0 && tp - 1 < ntok &&
				   propstart <= tokp1get(tp-1))
					mfn.src = srcs[propstart:tokp1get(tp-1)];
				mfn.iv = mfn.iv | F_METHOD;
				if(gen != 0)
					mfn.iv = mfn.iv | F_GEN;
				if(asyncf != 0)
					mfn.iv = mfn.iv | F_ASYNC;
				p.iv = p.iv | OF_METHOD | kind;
				p.b = mfn;
				p.c = kexpr;
			}else{
				if(kind != 0 || gen != 0 || asyncf != 0){
					perr = "expected '('";
					break;
				}
				if(computed != 0){
					if(!eatp(":")){
						perr = "expected ':'";
						break;
					}
					p.a = parseAssign();
					p.c = kexpr;
				}else if(eatp(":")){
					p.iv = p.iv | OF_COLON;
					if(key == "__proto__" &&
					   computed == 0){
						if(hasproto != 0)
							n.dup = 1;
						hasproto = 1;
					}
					p.a = parseAssign();
				}else{
					if(keyk != TK_ID)
						perr = "SyntaxError: invalid shorthand property";
					else if(kwd(key))
						perr = "SyntaxError: reserved word as identifier";
					else if(key == "await" &&
					   (asyncparse > 0 || staticdepth > 0 || moduleparse > 0))
						perr = "SyntaxError: await is not allowed";
					p.a = mkid(key);
					if(eatp("=")){
						as := mknode(NK_ASSIGN);
						as.s = "=";
						as.a = p.a;
						as.b = parseAssign();
						p.a = as;
						p.iv = p.iv |
							OF_SHORTHAND_DEFAULT;
					}
				}
			}
			nodeadd(n, p);
			if(!eatp(",")) break;
		}
		expectp("}");
		if(n.kids != nil)
			n.kids = n.kids[0:n.n];
		noin = sno;
		return n;
	}
	perr = "expected expression";
	return nil;
}

# ---------------- bytecode emitter ----------------

# opcode lookup by name
opnum(name: string): int
{
	for(i := 0; i < 256; i++)
		if(meta->opname(i) == name)
			return i;
	return -1;
}

Ctrl: adt {
	bps:	array of int;
	nbp:	int;
	cps:	array of int;
	ncp:	int;
	ctarget:	int;
	isloop:	int;
	islabel:	int;
	label:	string;
	labels:	array of string;
	nlabels:	int;
};

FinCtx: adt {
	d:	int;
	pos:	array of int;
	npos:	int;
	inbody:	int;
	foruse:	int;
	usemarker:	int;
	forlevel:	int;
	itclose:	int;
	loopidx:	int;
	dropmarker:	int;
};

CC: adt {
	parent:	ref CC;
	f:	ref JsRead->Func;
	params:	array of string;
	nparam:	int;
	vars:	array of string;
	nvar:	int;
	varCap:	int;
	clos:	array of string;
	ncl:	int;
	closidx:	array of int;
	closflags:	array of int;
	code:	array of byte;
	ncode:	int;
	cp:	array of JsRead->V;
	ncp:	int;
	strict:	int;
	direct:	int;
	isarrow:	int;
	thislocal:	int;
	fieldsidx:	int;
	t0:	int;
	t1:	int;
	t2:	int;
	ctrls:	array of Ctrl;
	nctrl:	int;
	retloc:	int;
	blockdepth:	int;
	lexnames:	array of string;
	nlex:	int;
	constnames:	array of string;
	nconst:	int;
	err:	string;
	lits:	array of ref Node;
	nlit:	int;
	pnames:	array of string;
	pkinds:	array of int;
	np:	int;
	ntmp:	int;
	iseval:	int;
	allowargs:	int;
	aliasFrom: array of string;
	aliasTo: array of string;
	nalias: int;
	aliasCap: int;
	pborig: array of string;
	pbhidden: array of string;
	npb: int;
	withs:	array of int;
	nwith:	int;
	cwith:	int;
	fins:	array of ref FinCtx;
	nfin:	int;
	fname:	string;
	pendlabels:	array of string;
	npendlabels:	int;
	derivedctor:	int;
	scripteval:	int;
	bindglx:	int;
	ismodule:	int;
	evaldyn:	int;
	isasyncgen:	int;
	optj:	array of int;
	optjn:	int;
	usel:	array of int;
	usea:	array of int;
	nuse:	int;
	paramtdz:	int;
	forlevels:	array of int;
	nfor:	int;
	geniters:	int;
	hoistfn:	int;
};

ccnew(parent: ref CC): ref CC
{
	c := ref CC;
	c.parent = parent;
	c.params = nil;
	c.vars = nil;
	c.varCap = 0;
	c.aliasCap = 0;
	c.clos = nil;
	c.closidx = nil;
	c.closflags = nil;
	c.code = array[64] of byte;
	c.cp = array[8] of JsRead->V;
	c.strict = 0;
	c.direct = 0;
	c.isarrow = 0;
	c.thislocal = -1;
	c.fieldsidx = -1;
	c.t0 = addvar(c, " <t0>");
	c.t1 = addvar(c, " <t1>");
	c.t2 = addvar(c, " <t2>");
	c.ctrls = nil;
	c.nctrl = 0;
	c.retloc = -1;
	c.blockdepth = 0;
	c.lexnames = nil;
	c.nlex = 0;
	c.constnames = nil;
	c.nconst = 0;
	c.pnames = nil;
	c.pkinds = nil;
	c.np = 0;
	c.err = "";
	c.withs = nil;
	c.nwith = 0;
	c.cwith = 0;
	c.fins = nil;
	c.nfin = 0;
	c.pendlabels = nil;
	c.npendlabels = 0;
	c.derivedctor = 0;
	c.scripteval = 0;
	c.bindglx = 0;
	c.pborig = nil;
	c.pbhidden = nil;
	c.npb = 0;
	c.ismodule = 0;
	c.evaldyn = 0;
	c.isasyncgen = 0;
	c.optj = nil;
	c.optjn = 0;
	c.usel = nil;
	c.usea = nil;
	c.nuse = 0;
	c.paramtdz = 0;
	c.forlevels = nil;
	c.nfor = 0;
	c.geniters = 0;
	c.hoistfn = 0;
	return c;
}

addpendlabel(c: ref CC, name: string)
{
	na := array[c.npendlabels + 1] of string;
	for(i := 0; i < c.npendlabels; i++)
		na[i] = c.pendlabels[i];
	na[c.npendlabels] = name;
	c.pendlabels = na;
	c.npendlabels++;
}

loopislabels(n: ref Node): int
{
	if(n == nil)
		return 0;
	if(n.k == NK_WHILE || n.k == NK_DOWHILE ||
	   n.k == NK_FOR || n.k == NK_FORIN)
		return 1;
	if(n.k == NK_LABEL)
		return loopislabels(n.a);
	return 0;
}

pushfin(c: ref CC, fc: ref FinCtx)
{
	na := array[c.nfin + 1] of ref FinCtx;
	for(i := 0; i < c.nfin; i++)
		na[i] = c.fins[i];
	na[c.nfin] = fc;
	c.fins = na;
	c.nfin++;
}

addfinpos(fc: ref FinCtx, p: int)
{
	na := array[fc.npos + 1] of int;
	for(i := 0; i < fc.npos; i++)
		na[i] = fc.pos[i];
	na[fc.npos] = p;
	fc.pos = na;
	fc.npos++;
}

emitgosub(c: ref CC): int
{
	emitop(c, "gosub");
	p := c.ncode;
	emit32(c, 0);
	return p;
}

# emit cleanup for finally contexts exited by a break/continue (k >= 0 is
# the target control index) or a return (k < 0)
pushDropMarker(c: ref CC)
{
	fc := ref FinCtx;
	fc.d = c.nctrl;
	fc.pos = nil;
	fc.npos = 0;
	fc.inbody = 0;
	fc.foruse = 0;
	fc.usemarker = 0;
	fc.forlevel = c.nfor;
	fc.itclose = 0;
	fc.loopidx = -1;
	fc.dropmarker = 1;
	pushfin(c, fc);
}

emitExitFin(c: ref CC, k: int, iscont: int)
{
	for(j := c.nfin - 1; j >= 0; j--){
		fc := c.fins[j];
		if(fc.dropmarker != 0){
			if(k >= 0 && fc.d <= k)
				break;
			emitop(c, "drop");
			continue;
		}
		if(fc.itclose != 0){
			if(k >= 0){
				if(fc.loopidx < k)
					break;
				if(iscont != 0 && fc.loopidx == k)
					continue;
			}
			if(fc.itclose == 1)
				emitop(c, "iterator_close");
			else
				emitop(c, "drop");
			continue;
		}
		if(k >= 0){
			if(fc.foruse != 0){
				if(k > fc.d)
					break;
				if(k == fc.d && iscont != 0)
					break;
			}else if(fc.d <= k)
				break;
		}
		if(fc.inbody != 0)
			emitop(c, "drop");
		else{
			p := emitgosub(c);
			addfinpos(fc, p);
			if(fc.usemarker != 0)
				emitop(c, "drop");
		}
	}
}

pushForLevel(c: ref CC, kind: int)
{
	na := array[c.nfor + 1] of int;
	for(i := 0; i < c.nfor; i++)
		na[i] = c.forlevels[i];
	na[c.nfor] = kind;
	c.forlevels = na;
	c.nfor++;
}

popForLevel(c: ref CC)
{
	if(c.nfor > 0)
		c.nfor--;
}

emitFinOne(c: ref CC, fc: ref FinCtx)
{
	if(fc.dropmarker != 0){
		emitop(c, "drop");
		return;
	}
	if(fc.inbody != 0){
		emitop(c, "drop");
		return;
	}
	p := emitgosub(c);
	addfinpos(fc, p);
	if(fc.usemarker != 0)
		emitop(c, "drop");
}

emitReturnCleanup(c: ref CC)
{
	lvl := c.nfor;
	while(lvl > 0){
		for(j := c.nfin - 1; j >= 0; j--)
			if(c.fins[j].forlevel == lvl)
				emitFinOne(c, c.fins[j]);
		if(c.forlevels[lvl - 1] == 1)
			emitop(c, "iterator_close");
		else
			emitop(c, "drop");
		lvl--;
	}
	for(j := c.nfin - 1; j >= 0; j--)
		if(c.fins[j].forlevel == 0)
			emitFinOne(c, c.fins[j]);
}

pushwith(c: ref CC, slot: int)
{
	na := array[c.nwith + 1] of int;
	for(i := 0; i < c.nwith; i++)
		na[i] = c.withs[i];
	na[c.nwith] = slot;
	c.withs = na;
	c.nwith++;
}

iswithname(name: string): int
{
	if(name == "" || name[0] == ' ' || name[0] == '#')
		return 0;
	if(name == "this" || name == "super" || name == "new")
		return 0;
	return 1;
}

useWith(c: ref CC, name: string): int
{
	if(c.nwith == 0 || iswithname(name) == 0)
		return 0;
	if(c.nwith == c.cwith){
		(k, idx) := resolve(c, name);
		if(k == 1 || k == 2)
			return 0;
	}
	return 1;
}

emitb(c: ref CC, b: int)
{
	if(c.ncode >= len c.code){
		na := array[len c.code * 2] of byte;
		for(i := 0; i < c.ncode; i++)
			na[i] = c.code[i];
		c.code = na;
	}
	c.code[c.ncode] = byte b;
	c.ncode++;
}

emit16(c: ref CC, v: int)
{
	emitb(c, v & 255);
	emitb(c, (v >> 8) & 255);
}

emit32(c: ref CC, v: int)
{
	emitb(c, v & 255);
	emitb(c, (v >> 8) & 255);
	emitb(c, (v >> 16) & 255);
	emitb(c, (v >> 24) & 255);
}

emitleb(c: ref CC, v: int)
{
	while(v >= 128){
		emitb(c, (v & 127) | 128);
		v = v >> 7;
	}
	emitb(c, v);
}

atomid(r: ref JsRead->R, name: string): int
{
	na := array[len r.atoms + 1] of string;
	for(i := 0; i < len r.atoms; i++)
		na[i] = r.atoms[i];
	na[len r.atoms] = name;
	r.atoms = na;
	return r.firstatom + len r.atoms - 1;
}

emitop(c: ref CC, name: string)
{
	op := opnum(name);
	if(op < 0){
		c.err = "missing opcode " + name;
		return;
	}
	emitb(c, op);
}

emitopatom(c: ref CC, name: string, atom: int)
{
	emitop(c, name);
	emit32(c, atom);
}

addcp(c: ref CC, v: JsRead->V): int
{
	if(c.ncp >= len c.cp){
		na := array[len c.cp * 2] of JsRead->V;
		for(i := 0; i < c.ncp; i++)
			na[i] = c.cp[i];
		c.cp = na;
	}
	c.cp[c.ncp] = v;
	c.ncp++;
	return c.ncp - 1;
}

addvarunique(c: ref CC, name: string): int
{
	if(c.nvar >= c.varCap){
		nc := c.varCap * 2;
		if(nc < 8)
			nc = 8;
		na := array[nc] of string;
		for(i := 0; i < c.nvar; i++)
			na[i] = c.vars[i];
		c.vars = na;
		c.varCap = nc;
	}
	c.vars[c.nvar] = name;
	c.nvar++;
	return c.nvar - 1;
}

addvar(c: ref CC, name: string): int
{
	for(i := 0; i < c.nvar; i++)
		if(c.vars[i] == name)
			return i;
	return addvarunique(c, name);
}

addparam(c: ref CC, name: string): int
{
	na := array[c.nparam + 1] of string;
	for(i := 0; i < c.nparam; i++)
		na[i] = c.params[i];
	na[c.nparam] = name;
	c.params = na;
	c.nparam++;
	return c.nparam - 1;
}

# resolve finds an identifier: 0 global, 1 arg, 2 local, 3 closure, 4 dynamic
genhidden(name: string): int
{
	if(name == "")
		return 0;
	if(name[0] == ' ' || name[0] == '#' || name[0] == '<')
		return 1;
	if(len name >= 3 && name[0] == '$'){
		if(name[1] == 'b' && (name[2] == 'f' ||
		   name[2] == 'l' || name[2] == 'd'))
			return 1;
		if(name[1] == 'c' && (name[2] == 'p' || name[2] == 'e'))
			return 1;
		if(name[1] == 'e' && name[2] == 'c')
			return 1;
	}
	if(len name >= 5 && name[0:5] == "$parg")
		return 1;
	return 0;
}

resolve(c: ref CC, name: string): (int, int)
{
	# block-scoped names are renamed to a hidden local in this unit; aliases
	# of enclosing units are resolved through the normal parent recursion so
	# that closures are created correctly
	for(j := c.nalias - 1; j >= 0; j--)
		if(c.aliasFrom[j] == name)
			return resolve(c, c.aliasTo[j]);
	if(c.ismodule != 0){
		for(i0 := 0; i0 < c.ncl; i0++)
			if(c.clos[i0] == name)
				return (3, i0);
	}
	for(i := c.nparam - 1; i >= 0; i--)
		if(c.params[i] == name)
			return (1, i);
	for(i = 0; i < c.nvar; i++)
		if(c.vars[i] == name){
			# top-level var/function bindings of a non-strict eval
			# live in the caller/global variable environment
			if(c.iseval != 0 &&
			   (c.strict == 0 || c.scripteval != 0) &&
			   islex(c, name) == 0 && name != "this" &&
			   genhidden(name) == 0)
				continue;
			return (2, i);
		}
	for(i = 0; i < c.ncl; i++)
		if(c.clos[i] == name)
			return (3, i);
	if(c.parent != nil){
		(k, idx) := resolve(c.parent, name);
		if(k == 1){
			ci := addclose(c, name, idx, 1);
			return (3, ci);
		}
		if(k == 2){
			ci := addclose(c, name, idx + c.parent.nparam, 2);
			return (3, ci);
		}
		if(k == 3){
			ci := addclose(c, name, idx, 0);
			return (3, ci);
		}
	}
	if(c.direct != 0)
		return (4, 0);
	return (0, 0);
}

emitPrivBind(c: ref CC, name: string)
{
	emitopatom(c, "get_var", atomid(rc, "__dynget"));
	pushstr(c, name);
	emitop(c, "call1");
}

forcePrivCaptures(fc: ref CC, c: ref CC)
{
	for(q := c; q != nil; q = q.parent)
		for(i := 0; i < q.np; i++){
			nm := q.pnames[i];
			space := 0;
			for(j := 0; j < len nm; j++)
				if(nm[j] == ' ')
					space = 1;
			if(space == 0)
				resolve(fc, nm);
		}
}

addclose(c: ref CC, name: string, idx: int, isarg: int): int
{
	for(i := 0; i < c.ncl; i++)
		if(c.clos[i] == name)
			return i;
	na := array[c.ncl + 1] of string;
	ni := array[c.ncl + 1] of int;
	nf := array[c.ncl + 1] of int;
	for(i = 0; i < c.ncl; i++){
		na[i] = c.clos[i];
		ni[i] = c.closidx[i];
		nf[i] = c.closflags[i];
	}
	na[c.ncl] = name;
	ni[c.ncl] = idx;
	nf[c.ncl] = 0;
	if(isarg == 1) nf[c.ncl] = 3;		# local + arg
	else if(isarg == 2) nf[c.ncl] = 1;	# parent local
	c.clos = na;
	c.closidx = ni;
	c.closflags = nf;
	c.ncl++;
	return c.ncl - 1;
}

# ---------------- module preparation ----------------

findmodslot(c: ref CC, name: string): int
{
	if(c.ismodule == 0)
		return -1;
	for(i := 0; i < c.ncl; i++)
		if(c.clos[i] == name)
			return i;
	return -1;
}

addmodslot(c: ref CC, name: string, flags: int): int
{
	if(name == "")
		return -1;
	idx := findmodslot(c, name);
	if(idx >= 0)
		return idx;
	i := c.ncl;
	na := array[i + 1] of string;
	ni := array[i + 1] of int;
	nf := array[i + 1] of int;
	for(j := 0; j < i; j++){
		na[j] = c.clos[j];
		ni[j] = c.closidx[j];
		nf[j] = c.closflags[j];
	}
	na[i] = name;
	ni[i] = i;
	nf[i] = flags;
	c.clos = na;
	c.closidx = ni;
	c.closflags = nf;
	c.ncl = i + 1;
	if((flags & 4) != 0)
		markconst(c, name);
	return i;
}

allocModPat(c: ref CC, pat: ref Node, flags: int)
{
	names := patAllNames(nil, pat);
	for(i := 0; i < len names; i++)
		addmodslot(c, names[i], flags);
}

allocModDecl(c: ref CC, decl: ref Node)
{
	if(decl == nil)
		return;
	if(decl.k == NK_VAR){
		flags := 1;
		if(decl.s == "let")
			flags = 9;
		else if(decl.s == "const")
			flags = 13;
		for(i := 0; i < decl.n; i++){
			d := decl.kids[i];
			if(d == nil)
				continue;
			if(d.a != nil && (d.a.k == NK_ARRAY ||
			   d.a.k == NK_OBJECT))
				allocModPat(c, d.a, flags);
			else if(d.s != "")
				addmodslot(c, d.s, flags);
		}
		return;
	}
	if(decl.k == NK_FUNCDECL){
		addmodslot(c, decl.s, 1);
		return;
	}
	if(decl.k == NK_CLASSDECL)
		addmodslot(c, decl.s, 9);
}

allocNestedVars(c: ref CC, n: ref Node)
{
	if(n == nil)
		return;
	case n.k {
	NK_VAR =>
		if(n.s == "var")
			for(i := 0; i < n.n; i++){
				d := n.kids[i];
				if(d == nil)
					continue;
				if(d.a != nil &&
				   (d.a.k == NK_ARRAY ||
				    d.a.k == NK_OBJECT))
					allocModPat(c, d.a, 1);
				else if(d.s != "")
					addmodslot(c, d.s, 1);
			}
	NK_BLOCK or NK_PROGRAM =>
		for(i := 0; i < n.n; i++)
			allocNestedVars(c, n.kids[i]);
	NK_IF =>
		allocNestedVars(c, n.b);
		allocNestedVars(c, n.c);
	NK_WHILE or NK_DOWHILE or NK_WITH =>
		allocNestedVars(c, n.b);
	NK_FOR =>
		allocNestedVars(c, n.a);
		allocNestedVars(c, n.d);
	NK_FORIN =>
		allocNestedVars(c, n.a);
		allocNestedVars(c, n.d);
	NK_TRY =>
		allocNestedVars(c, n.a);
		allocNestedVars(c, n.b);
		allocNestedVars(c, n.c);
	NK_SWITCH =>
		for(i := 0; i < n.n; i++)
			allocNestedVars(c, n.kids[i]);
	NK_CASE =>
		for(i := 0; i < n.n; i++)
			allocNestedVars(c, n.kids[i]);
	NK_LABEL =>
		allocNestedVars(c, n.a);
	}
}

attrsObject(n: ref Node): (ref JsRead->Obj, string)
{
	if(n == nil)
		return (nil, "");
	o := ref JsRead->Obj;
	o.cls = 0;
	o.nkind = 0;
	o.props = array[n.n] of JsRead->Prop;
	for(i := 0; i < n.n; i++){
		p := n.kids[i];
		if(p == nil || p.k != NK_PROP ||
		   (p.iv & OF_COMPUTED) != 0 ||
		   p.a == nil || p.a.k != NK_STR)
			return (nil, "SyntaxError: invalid import attribute");
		for(j := 0; j < i; j++)
			if(o.props[j].name == p.s)
				return (nil, "SyntaxError: duplicate import attribute");
		v: JsRead->V;
		v.tag = JsRead->VSTR;
		v.s = p.a.s;
		o.props[i] = JsRead->Prop(p.s, v, 0);
	}
	o.nprop = n.n;
	return (o, "");
}

modAddReq(m: ref JsRead->Mod, spec: string,
          attrs: ref Node): (int, string)
{
	v: JsRead->V;
	v.tag = JsRead->VUNDEF;
	if(attrs != nil){
		(o, e) := attrsObject(attrs);
		if(e != "")
			return (-1, e);
		v.tag = JsRead->VOBJ;
		v.o = o;
	}
	i := len m.reqs;
	na := array[i + 1] of JsRead->Prop;
	for(j := 0; j < i; j++)
		na[j] = m.reqs[j];
	na[i] = JsRead->Prop(spec, v, 0);
	m.reqs = na;
	return (i, "");
}

modAddImport(m: ref JsRead->Mod, item: JsRead->Import)
{
	i := len m.imports;
	na := array[i + 1] of JsRead->Import;
	for(j := 0; j < i; j++)
		na[j] = m.imports[j];
	na[i] = item;
	m.imports = na;
	m.nimport = i + 1;
}

modHasExport(m: ref JsRead->Mod, name: string): int
{
	for(i := 0; i < len m.exports; i++)
		if(m.exports[i].name == name)
			return 1;
	return 0;
}

modAddExport(m: ref JsRead->Mod, name: string, kind: int,
             vidx: int, req: int, local: string): string
{
	if(modHasExport(m, name))
		return "SyntaxError: duplicate export '" + name + "'";
	i := len m.exports;
	na := array[i + 1] of JsRead->Export;
	for(j := 0; j < i; j++)
		na[j] = m.exports[j];
	na[i].name = name;
	na[i].kind = kind;
	na[i].vidx = vidx;
	na[i].req = req;
	na[i].local = local;
	m.exports = na;
	m.nexport = i + 1;
	return "";
}

modAddStar(m: ref JsRead->Mod, req: int)
{
	i := len m.stars;
	na := array[i + 1] of int;
	for(j := 0; j < i; j++)
		na[j] = m.stars[j];
	na[i] = req;
	m.stars = na;
	m.nstar = i + 1;
}

scanTopAwait(n: ref Node): int
{
	if(n == nil)
		return 0;
	case n.k {
	NK_FUNC or NK_ARROW or NK_CLASSDECL or NK_CLASS =>
		return 0;
	NK_AWAIT =>
		return 1;
	}
	if(scanTopAwait(n.a) != 0 || scanTopAwait(n.b) != 0 ||
	   scanTopAwait(n.c) != 0 || scanTopAwait(n.d) != 0)
		return 1;
	if(n.kids != nil)
		for(i := 0; i < n.n; i++)
			if(scanTopAwait(n.kids[i]) != 0)
				return 1;
	return 0;
}

scanDirectEval(n: ref Node): int
{
	if(n == nil)
		return 0;
	case n.k {
	NK_FUNC or NK_ARROW or NK_CLASSDECL or NK_CLASS =>
		return 0;
	NK_CALL =>
		if(n.a != nil && n.a.k == NK_IDENT &&
		   n.a.s == "eval" && n.a.opt == 0)
			return 1;
	}
	if(scanDirectEval(n.a) != 0 || scanDirectEval(n.b) != 0 ||
	   scanDirectEval(n.c) != 0 || scanDirectEval(n.d) != 0)
		return 1;
	if(n.kids != nil)
		for(i := 0; i < n.n; i++)
			if(scanDirectEval(n.kids[i]) != 0)
				return 1;
	return 0;
}

modulePrepare(c: ref CC, prog: ref Node, m: ref JsRead->Mod): string
{
	i: int;
	lexnames: array of string = nil;
	varnames: array of string;
	ii: JsRead->Import;
	# pass 1: allocate module environment slots and dependency entries
	for(i = 0; i < prog.n; i++){
		st := prog.kids[i];
		if(st == nil)
			continue;
		case st.k {
		NK_IMPORT =>
			(ri, e) := modAddReq(m, st.s, st.a);
			if(e != "")
				return e;
			st.ix = ri;
			for(j1 := 0; j1 < st.n; j1++){
				impn := st.kids[j1];
				if(impn == nil || impn.k != NK_IMP)
					continue;
				slot := addmodslot(c, impn.s, 12);
				lexnames = appendname(lexnames,
					len lexnames, impn.s);
				ii.vidx = slot;
				ii.isstar = 0;
				if(impn.iv == 2)
					ii.isstar = 1;
				ii.isdefer = 0;
				ii.issource = 0;
				if((st.iv & 2) != 0)
					ii.isdefer = 1;
				if((st.iv & 4) != 0)
					ii.issource = 1;
				ii.name = impn.s2;
				ii.req = ri;
				modAddImport(m, ii);
			}
		NK_EXPORT =>
			if(st.iv == 2 || st.iv == 3 || st.iv == 4){
				(ri2, e2) := modAddReq(m, st.s, st.a);
				if(e2 != "")
					return e2;
				st.ix = ri2;
			}else if(st.iv == 0){
				if(st.a != nil){
					st.a.mgl = 1;
					allocModDecl(c, st.a);
					if(st.a.k == NK_FUNCDECL ||
					   st.a.k == NK_CLASSDECL)
						lexnames = appendname(
							lexnames,
							len lexnames,
							st.a.s);
					else if(st.a.k == NK_VAR &&
					   st.a.s != "var"){
						ln := declNames(st.a, nil);
						for(li := 0;
						    li < len ln; li++)
							lexnames =
							    appendname(
								lexnames,
								len lexnames,
								ln[li]);
					}
				}
			}else if(st.iv == 5){
				a := st.a;
				if(a != nil && a.k == NK_FUNCDECL){
					a.mgl = 1;
					nm := a.s;
					if(nm == "")
						nm = "*default*";
					st.ix = addmodslot(c, nm, 1);
					lexnames = appendname(lexnames,
						len lexnames, nm);
				}else if(a != nil && a.k == NK_CLASS){
					nm2 := a.s;
					if(nm2 == ""){
						nm2 = "*default*";
						a.s = "default";
					}
					st.ix = addmodslot(c, nm2, 9);
					lexnames = appendname(lexnames,
						len lexnames, nm2);
				}else{
					st.ix = addmodslot(c, "*default*", 9);
					lexnames = appendname(lexnames,
						len lexnames, "*default*");
				}
			}
		NK_FUNCDECL =>
			st.mgl = 1;
			addmodslot(c, st.s, 1);
			lexnames = appendname(lexnames, len lexnames,
				st.s);
		NK_CLASSDECL =>
			st.mgl = 1;
			addmodslot(c, st.s, 9);
			lexnames = appendname(lexnames, len lexnames,
				st.s);
		NK_VAR =>
			if(st.s == "var")
				allocModDecl(c, st);
			else{
				st.mgl = 1;
				allocModDecl(c, st);
				ln2 := declNames(st, nil);
				for(li2 := 0; li2 < len ln2; li2++)
					lexnames = appendname(lexnames,
						len lexnames, ln2[li2]);
			}
		* =>
			allocNestedVars(c, st);
		}
	}
	varnames = varListEE(prog, 0, nil);
	for(li3 := 0; li3 < len lexnames; li3++){
		for(lj3 := li3 + 1; lj3 < len lexnames; lj3++)
			if(lexnames[lj3] == lexnames[li3])
				return "SyntaxError: redeclaration of " +
					lexnames[li3];
		for(lj4 := 0; lj4 < len varnames; lj4++)
			if(varnames[lj4] == lexnames[li3])
				return "SyntaxError: redeclaration of " +
					lexnames[li3];
	}
	# pass 2: export metadata (all local bindings now known)
	for(i = 0; i < prog.n; i++){
		st := prog.kids[i];
		if(st == nil || st.k != NK_EXPORT)
			continue;
		if(st.iv == 0){
			d := st.a;
			if(d == nil)
				continue;
			if(d.k == NK_VAR){
				for(j2 := 0; j2 < d.n; j2++){
					dd := d.kids[j2];
					if(dd == nil)
						continue;
					if(dd.a != nil &&
					   (dd.a.k == NK_ARRAY ||
					    dd.a.k == NK_OBJECT)){
						ns := patAllNames(nil, dd.a);
						for(k1 := 0; k1 < len ns; k1++){
							slot := findmodslot(c,
								ns[k1]);
							e := modAddExport(m,
								ns[k1], 0, slot,
								-1, "");
							if(e != "")
								return e;
						}
					}else if(dd.s != ""){
						slot2 := findmodslot(c,
							dd.s);
						e2 := modAddExport(m,
							dd.s, 0, slot2,
							-1, "");
						if(e2 != "")
							return e2;
					}
				}
			}else if(d.k == NK_FUNCDECL ||
			   d.k == NK_CLASSDECL){
				slot3 := findmodslot(c, d.s);
				e3 := modAddExport(m, d.s, 0,
					slot3, -1, "");
				if(e3 != "")
					return e3;
			}
		}else if(st.iv == 1){
			for(j3 := 0; j3 < st.n; j3++){
				sp := st.kids[j3];
				if(sp == nil)
					continue;
				slot4 := findmodslot(c, sp.s);
				if(slot4 < 0)
					return "SyntaxError: export '" +
						sp.s + "' is not defined";
				e4 := modAddExport(m, sp.s2, 0,
					slot4, -1, "");
				if(e4 != "")
					return e4;
			}
		}else if(st.iv == 2){
			for(j4 := 0; j4 < st.n; j4++){
				sp2 := st.kids[j4];
				if(sp2 == nil)
					continue;
				e5 := modAddExport(m, sp2.s2, 1,
					-1, st.ix, sp2.s);
				if(e5 != "")
					return e5;
			}
		}else if(st.iv == 3){
			modAddStar(m, st.ix);
		}else if(st.iv == 4){
			e6 := modAddExport(m, st.s2, 1, -1,
				st.ix, "*");
			if(e6 != "")
				return e6;
		}else if(st.iv == 5){
			e7 := modAddExport(m, "default", 0,
				st.ix, -1, "");
			if(e7 != "")
				return e7;
		}
	}
	if(scanTopAwait(prog) != 0)
		m.tla = 1;
	return "";
}

# predeclare hoisted vars and function declarations
collectDecls(c: ref CC, n: ref Node)
{
	if(n == nil) return;
	case n.k {
	NK_VAR =>
		if(c.ismodule != 0 &&
		   (n.s == "var" || n.mgl != 0)){
			;
		}else if(n.gl != 0){
			;
		}else for(i := 0; i < n.n; i++)
			if(n.kids[i] != nil){
				if(n.kids[i].a != nil &&
				   (n.kids[i].a.k == NK_ARRAY ||
				    n.kids[i].a.k == NK_OBJECT)){
					collectPat(c, n.kids[i].a);
					if(n.s == "const")
						markPatConst(c, n.kids[i].a);
					continue;
				}
				addvar(c, n.kids[i].s);
				if(n.s != "var")
					marklex(c, n.kids[i].s);
				if(n.s == "const")
					markconst(c, n.kids[i].s);
			}
	NK_FUNCDECL =>
		if(c.ismodule == 0 || n.mgl == 0)
			addvar(c, n.s);
	NK_CLASSDECL =>
		if(n.gl == 0 &&
		   (c.ismodule == 0 || n.mgl == 0)){
			addvar(c, n.s);
			marklex(c, n.s);
		}
	NK_BLOCK or NK_PROGRAM =>
		for(i := 0; i < n.n; i++)
			collectDecls(c, n.kids[i]);
	NK_IF =>
		collectDecls(c, n.b);
		collectDecls(c, n.c);
	NK_WHILE or NK_DOWHILE or NK_WITH =>
		collectDecls(c, n.b);
	NK_FOR =>
		if(n.a != nil) collectDecls(c, n.a);
		collectDecls(c, n.d);
	NK_FORIN =>
		if(n.a != nil) collectDecls(c, n.a);
		collectDecls(c, n.d);
	NK_TRY =>
		collectDecls(c, n.a);
		collectDecls(c, n.b);
		collectDecls(c, n.c);
		if(n.d != nil && (n.d.k == NK_ARRAY || n.d.k == NK_OBJECT))
			collectPat(c, n.d);
		else if(n.s != "")
			addvar(c, n.s);
	NK_LABEL =>
		collectDecls(c, n.a);
	NK_SWITCH =>
		for(i := 0; i < n.n; i++)
			collectDecls(c, n.kids[i]);
	NK_CASE =>
		for(i := 0; i < n.n; i++)
			collectDecls(c, n.kids[i]);
	}
}

# private-name kind bitmask: 1 field, 2 method, 4 getter, 8 setter
pkind(c: ref CC, name: string): int
{
	for(q := c; q != nil; q = q.parent)
		for(i := 0; i < q.np; i++)
			if(q.pnames[i] == name)
				return q.pkinds[i];
	return 0;
}

privsuffix(iv: int): string
{
	k := (iv & CE_KINDMASK) >> 1;
	if(k == 1)
		return " <g>";
	if(k == 2)
		return " <s>";
	return " <m>";
}

addpname(c: ref CC, name: string, kind: int)
{
	for(i := 0; i < c.np; i++)
		if(c.pnames[i] == name){
			c.pkinds[i] = c.pkinds[i] | kind;
			return;
		}
	na := array[c.np + 1] of string;
	nk := array[c.np + 1] of int;
	for(i = 0; i < c.np; i++){
		na[i] = c.pnames[i];
		nk[i] = c.pkinds[i];
	}
	na[c.np] = name;
	nk[c.np] = kind;
	c.pnames = na;
	c.pkinds = nk;
	c.np++;
}

marklex(c: ref CC, name: string)
{
	for(i := 0; i < c.nlex; i++)
		if(c.lexnames[i] == name)
			return;
	na := array[c.nlex + 1] of string;
	for(i = 0; i < c.nlex; i++)
		na[i] = c.lexnames[i];
	na[c.nlex] = name;
	c.lexnames = na;
	c.nlex++;
}

islex(c: ref CC, name: string): int
{
	for(i := 0; i < c.nlex; i++)
		if(c.lexnames[i] == name)
			return 1;
	return 0;
}

markconst(c: ref CC, name: string)
{
	for(i := 0; i < c.nconst; i++)
		if(c.constnames[i] == name)
			return;
	na := array[c.nconst + 1] of string;
	for(i = 0; i < c.nconst; i++)
		na[i] = c.constnames[i];
	na[c.nconst] = name;
	c.constnames = na;
	c.nconst++;
}

isconst(c: ref CC, name: string): int
{
	for(i := 0; i < c.nconst; i++)
		if(c.constnames[i] == name)
			return 1;
	return 0;
}

markPatConst(c: ref CC, pat: ref Node)
{
	if(pat == nil)
		return;
	case pat.k {
	NK_IDENT =>
		if(pat.s != "")
			markconst(c, pat.s);
	NK_ARRAY =>
		for(i := 0; i < pat.n; i++)
			if(pat.kids[i] != nil)
				markPatConst(c, pat.kids[i]);
	NK_OBJECT =>
		for(i := 0; i < pat.n; i++)
			if(pat.kids[i] != nil)
				markPatConst(c, pat.kids[i].a);
	NK_PROP =>
		markPatConst(c, pat.a);
	NK_ASSIGN or NK_REST =>
		markPatConst(c, pat.a);
	}
}

# emit the TDZ check for the value currently on the stack
emit_tdzcheck(c: ref CC, name: string)
{
	emitop(c, "dup");
	emitopatom(c, "get_var", atomid(rc, "__tdz"));
	emitop(c, "strict_eq");
	jok := emitjump(c, "if_false");
	emitop(c, "drop");
	emitopatom(c, "get_var", atomid(rc, "ReferenceError"));
	emitop(c, "dup");
	pushstr(c, name + " is not defined");
	emitop(c, "call_constructor");
	emit16(c, 1);
	emitop(c, "throw");
	patch(c, jok);
}

emitPutField(c: ref CC, name: string)
{
	if(c.strict != 0)
		emitopatom(c, "put_field_strict", atomid(rc, name));
	else
		emitopatom(c, "put_field", atomid(rc, name));
}

emitThrowRef(c: ref CC, msg: string)
{
	emitopatom(c, "get_var", atomid(rc, "ReferenceError"));
	emitop(c, "dup");
	pushstr(c, msg);
	emitop(c, "call_constructor");
	emit16(c, 1);
	emitop(c, "throw");
}

# collect names declared by statements (not inside nested functions)
namein(names: array of string, n: int, x: string): int
{
	for(i := 0; i < n; i++)
		if(names[i] == x)
			return 1;
	return 0;
}

addname(names: array of string, n: int, x: string): array of string
{
	if(namein(names, n, x))
		return names;
	na := array[n + 1] of string;
	for(i := 0; i < n; i++)
		na[i] = names[i];
	na[n] = x;
	return na;
}

# ---------------- Annex B eval block functions ----------------

# lexical names declared directly by a statement list (Program excludes
# function declarations: those are var-scoped at the top level)
lexNames(n: ref Node, isprog: int): array of string
{
	out: array of string;
	for(i := 0; i < n.n; i++){
		k := n.kids[i];
		if(k == nil)
			continue;
		if(k.k == NK_VAR && k.s != "var"){
			for(j := 0; j < k.n; j++)
				if(k.kids[j] != nil){
					if(k.kids[j].a != nil &&
					   (k.kids[j].a.k == NK_ARRAY ||
					    k.kids[j].a.k == NK_OBJECT)){
						out = patNames(out, k.kids[j].a);
					}else
						out = addname(out, len out,
							k.kids[j].s);
				}
		}else if(k.k == NK_CLASSDECL)
			out = addname(out, len out, k.s);
		else if(k.k == NK_FUNCDECL && isprog == 0){
			nm0 := k.s;
			if(k.d != nil)
				nm0 = k.d.s;
			out = addname(out, len out, nm0);
		}
	}
	return out;
}

patNames(out: array of string, pat: ref Node): array of string
{
	if(pat == nil)
		return out;
	case pat.k {
	NK_IDENT =>
		out = addname(out, len out, pat.s);
	NK_ARRAY =>
		for(i := 0; i < pat.n; i++)
			if(pat.kids[i] != nil)
				out = patNames(out, pat.kids[i]);
	NK_OBJECT =>
		for(i := 0; i < pat.n; i++)
			if(pat.kids[i] != nil)
				out = patNames(out, pat.kids[i].a);
	NK_ASSIGN or NK_REST or NK_PROP =>
		out = patNames(out, pat.a);
	}
	return out;
}

# names declared by a declaration node (any kind), including patterns
declNames(d: ref Node, out: array of string): array of string
{
	if(d == nil)
		return out;
	for(j := 0; j < d.n; j++){
		if(d.kids[j] == nil)
			continue;
		if(d.kids[j].a != nil &&
		   (d.kids[j].a.k == NK_ARRAY || d.kids[j].a.k == NK_OBJECT))
			out = patNames(out, d.kids[j].a);
		else if(d.kids[j].s != "")
			out = addname(out, len out, d.kids[j].s);
	}
	return out;
}

# lexical names declared by the case clauses of a switch (CaseBlock scope)
caseLexNames(sw: ref Node): array of string
{
	out: array of string;
	for(i := 0; i < sw.n; i++){
		c := sw.kids[i];
		if(c == nil)
			continue;
		for(j := 0; j < c.n; j++){
			k := c.kids[j];
			if(k == nil)
				continue;
			if(k.k == NK_VAR && k.s != "var")
				out = declNames(k, out);
			else if(k.k == NK_CLASSDECL)
				out = addname(out, len out, k.s);
			else if(k.k == NK_FUNCDECL){
				nmk := k.s;
				if(k.d != nil)
					nmk = k.d.s;
				out = addname(out, len out, nmk);
			}
		}
	}
	return out;
}

annexScan(n: ref Node, anc: array of string, cats: array of string)
{
	if(n == nil)
		return;
	case n.k {
	NK_BLOCK =>
		# direct block-level function declarations are candidates
		for(a1 := 0; a1 < n.n; a1++){
			k := n.kids[a1];
			if(k != nil && k.k == NK_FUNCDECL && k.d == nil &&
			   k.a != nil &&
			   (k.a.iv & (F_GEN | F_ASYNC)) == 0){
				orig := k.s;
				conf := 0;
				for(a2 := 0; a2 < len anc; a2++)
					if(anc[a2] == orig)
						conf = 1;
				for(a3 := 0; a3 < len cats; a3++)
					if(cats[a3] == orig)
						conf = 1;
				if(conf == 0){
					k.iv = 1;
					annexnames = addname(annexnames,
						len annexnames, orig);
					# a top-level declaration of the same name
					# shares the binding: keep the plain name
					shared := 0;
					for(a9 := 0; a9 < len topnames; a9++)
						if(topnames[a9] == orig)
							shared = 1;
					if(shared != 0)
						continue;
				}
				k.d = mkid(orig);
				k.s = "$bf" + sys->sprint("%d", nbfn);
				nbfn++;
			}
		}
		deep := anc;
		lns := lexNames(n, 0);
		for(a4 := 0; a4 < len lns; a4++)
			deep = addname(deep, len deep, lns[a4]);
		for(a5 := 0; a5 < n.n; a5++)
			annexScan(n.kids[a5], deep, cats);
	NK_IF or NK_WHILE or NK_DOWHILE or NK_LABEL or NK_WITH =>
		annexScan(n.b, anc, cats);
		if(n.c != nil)
			annexScan(n.c, anc, cats);
		if(n.d != nil)
			annexScan(n.d, anc, cats);
	NK_FOR or NK_FORIN =>
		anc2 := anc;
		if(n.a != nil && n.a.k == NK_VAR && n.a.s != "var")
			anc2 = declNames(n.a, anc2);
		annexScan(n.d, anc2, cats);
	NK_TRY =>
		annexScan(n.a, anc, cats);
		if(n.b != nil){
			cc := cats;
			# only destructured catch parameters create a var conflict
			# (B.3.5 allows a simple binding identifier)
			if(n.d != nil && (n.d.k == NK_ARRAY || n.d.k == NK_OBJECT)){
				if(n.iv >= 0 && n.iv < len catchStart)
					for(ci := 0; ci < catchN[n.iv]; ci++)
						cc = addname(cc, len cc,
							catchOrig[catchStart[n.iv] + ci]);
			}
			annexScan(n.b, anc, cc);
		}
		if(n.c != nil)
			annexScan(n.c, anc, cats);
	NK_SWITCH =>
		for(a10 := 0; a10 < n.n; a10++){
			cs0 := n.kids[a10];
			if(cs0 == nil)
				continue;
			for(a11 := 0; a11 < cs0.n; a11++){
				k := cs0.kids[a11];
				if(k == nil || k.k != NK_FUNCDECL ||
				   k.d != nil || k.a == nil ||
				   (k.a.iv & (F_GEN | F_ASYNC)) != 0)
					continue;
				orig := k.s;
				conf := 0;
				for(a12 := 0; a12 < len anc; a12++)
					if(anc[a12] == orig)
						conf = 1;
				for(a13 := 0; a13 < len cats; a13++)
					if(cats[a13] == orig)
						conf = 1;
				if(conf == 0){
					k.iv = 1;
					annexnames = addname(annexnames,
						len annexnames, orig);
					shared := 0;
					for(a14 := 0; a14 < len topnames; a14++)
						if(topnames[a14] == orig)
							shared = 1;
					if(shared != 0)
						continue;
				}
				k.d = mkid(orig);
				k.s = "$bf" + sys->sprint("%d", nbfn);
				nbfn++;
			}
		}
		deep2 := anc;
		lns2 := caseLexNames(n);
		for(a6 := 0; a6 < len lns2; a6++)
			deep2 = addname(deep2, len deep2, lns2[a6]);
		for(a7 := 0; a7 < n.n; a7++)
			annexScan(n.kids[a7], deep2, cats);
	NK_CASE or NK_PROGRAM =>
		for(a8 := 0; a8 < n.n; a8++)
			annexScan(n.kids[a8], anc, cats);
	}
}

annexPrepare(prog: ref Node, extra: array of string)
{
	annexnames = nil;
	topnames = nil;
	# names declared at the top level of the eval body
	for(i := 0; i < prog.n; i++){
		k := prog.kids[i];
		if(k == nil)
			continue;
		if(k.k == NK_VAR && k.s == "var"){
			for(j := 0; j < k.n; j++)
				if(k.kids[j] != nil){
					if(k.kids[j].a != nil &&
					   (k.kids[j].a.k == NK_ARRAY ||
					    k.kids[j].a.k == NK_OBJECT))
						topnames = patNames(topnames,
							k.kids[j].a);
					else
						topnames = addname(topnames,
							len topnames,
							k.kids[j].s);
				}
		}else if(k.k == NK_FUNCDECL)
			topnames = addname(topnames, len topnames, k.s);
	}
	lns := lexNames(prog, 1);
	for(i = 0; i < len extra; i++)
		lns = addname(lns, len lns, extra[i]);
	for(i = 0; i < prog.n; i++)
		if(prog.kids[i] != nil)
			annexScan(prog.kids[i], lns, nil);
}

annexPrepareFunc(n: ref Node, strict: int)
{
	if(n == nil)
		return;
	st := strict;
	if(n.k == NK_CLASS || n.k == NK_CLASSDECL)
		st = 1;
	if((n.k == NK_FUNC || n.k == NK_ARROW) &&
	   n.a != nil && n.a.k == NK_BLOCK){
		for(di := 0; di < n.a.n; di++){
			s := n.a.kids[di];
			if(s == nil || s.k != NK_STR)
				break;
			if(isUseStrictNode(s)){
				st = 1;
				break;
			}
		}
		if(st == 0){
			ex: array of string = nil;
			for(pi := 0; pi < n.n; pi++){
				pk := n.kids[pi];
				if(pk == nil)
					continue;
				if(pk.a != nil &&
				   (pk.a.k == NK_ARRAY ||
				    pk.a.k == NK_OBJECT))
					ex = patNames(ex, pk.a);
				else if(pk.s != "")
					ex = addname(ex, len ex, pk.s);
			}
			svA := annexnames;
			svT := topnames;
			annexPrepare(n.a, ex);
			n.ax = annexnames;
			annexnames = svA;
			topnames = svT;
		}
	}
	annexPrepareFunc(n.a, st);
	annexPrepareFunc(n.b, st);
	annexPrepareFunc(n.c, st);
	annexPrepareFunc(n.d, st);
	if(n.kids != nil)
		for(i := 0; i < n.n; i++)
			annexPrepareFunc(n.kids[i], st);
}

collectVarNames(nnames: array of string, nn: int, n: ref Node): (array of string, int)
{
	if(n == nil) return (nnames, nn);
	case n.k {
	NK_VAR =>
		if(n.s == "var")
			for(i := 0; i < n.n; i++){
				if(n.kids[i] == nil)
					continue;
				if(n.kids[i].a != nil &&
				   (n.kids[i].a.k == NK_ARRAY ||
				    n.kids[i].a.k == NK_OBJECT)){
					nnames = patAllNames(nnames,
						n.kids[i].a);
					nn = len nnames;
				}else{
					nnames = addname(nnames, nn,
						n.kids[i].s);
					nn = len nnames;
				}
			}
	NK_FUNCDECL =>
		if(cvskipfunc == 0){
			nnames = addname(nnames, nn, n.s);
			nn = len nnames;
		}
	NK_BLOCK or NK_PROGRAM =>
		for(i := 0; i < n.n; i++)
			(nnames, nn) = collectVarNames(nnames, nn,
				n.kids[i]);
	NK_IF =>
		(nnames, nn) = collectVarNames(nnames, nn, n.b);
		(nnames, nn) = collectVarNames(nnames, nn, n.c);
	NK_WHILE or NK_DOWHILE =>
		(nnames, nn) = collectVarNames(nnames, nn, n.b);
	NK_FOR =>
		(nnames, nn) = collectVarNames(nnames, nn, n.a);
		(nnames, nn) = collectVarNames(nnames, nn, n.d);
	NK_FORIN =>
		(nnames, nn) = collectVarNames(nnames, nn, n.a);
		(nnames, nn) = collectVarNames(nnames, nn, n.d);
	NK_TRY =>
		(nnames, nn) = collectVarNames(nnames, nn, n.a);
		(nnames, nn) = collectVarNames(nnames, nn, n.b);
		(nnames, nn) = collectVarNames(nnames, nn, n.c);
	NK_SWITCH =>
		for(i := 0; i < n.n; i++)
			(nnames, nn) = collectVarNames(nnames, nn,
				n.kids[i]);
	NK_CASE =>
		for(i := 0; i < n.n; i++)
			(nnames, nn) = collectVarNames(nnames, nn,
				n.kids[i]);
	NK_LABEL =>
		(nnames, nn) = collectVarNames(nnames, nn, n.a);
	}
	return (nnames, nn);
}

collectNames(nnames: array of string, nn: int, n: ref Node): (array of string, int)
{
	if(n == nil) return (nnames, nn);
	case n.k {
	NK_VAR =>
		for(i := 0; i < n.n; i++)
			if(n.kids[i] != nil){
				nnames = addname(nnames, nn, n.kids[i].s);
				nn = len nnames;
			}
	NK_FUNCDECL =>
		nnames = addname(nnames, nn, n.s);
		nn = len nnames;
	NK_CLASSDECL =>
		nnames = addname(nnames, nn, n.s);
		nn = len nnames;
	NK_BLOCK or NK_PROGRAM =>
		for(i := 0; i < n.n; i++){
			(nnames, nn) = collectNames(nnames, nn, n.kids[i]);
		}
	NK_IF =>
		(nnames, nn) = collectNames(nnames, nn, n.b);
		(nnames, nn) = collectNames(nnames, nn, n.c);
	NK_WHILE or NK_DOWHILE =>
		(nnames, nn) = collectNames(nnames, nn, n.b);
	NK_FOR =>
		(nnames, nn) = collectNames(nnames, nn, n.a);
		(nnames, nn) = collectNames(nnames, nn, n.d);
	NK_FORIN =>
		(nnames, nn) = collectNames(nnames, nn, n.a);
		(nnames, nn) = collectNames(nnames, nn, n.d);
	NK_TRY =>
		(nnames, nn) = collectNames(nnames, nn, n.a);
		(nnames, nn) = collectNames(nnames, nn, n.b);
		(nnames, nn) = collectNames(nnames, nn, n.c);
	NK_SWITCH =>
		for(i := 0; i < n.n; i++)
			(nnames, nn) = collectNames(nnames, nn, n.kids[i]);
	NK_CASE =>
		for(i := 0; i < n.n; i++)
			(nnames, nn) = collectNames(nnames, nn, n.kids[i]);
	NK_LABEL =>
		(nnames, nn) = collectNames(nnames, nn, n.a);
	}
	return (nnames, nn);
}

# ---------------- strict mode / parameter validation ----------------

badstrictname(nm: string): int
{
	return nm == "eval" || nm == "arguments" || nm == "yield" ||
		nm == "let" || nm == "static" || nm == "implements" ||
		nm == "interface" || nm == "package" ||
		nm == "private" || nm == "protected" ||
		nm == "public";
}

appendname(a: array of string, n: int, x: string): array of string
{
	na := array[n + 1] of string;
	for(i := 0; i < n; i++)
		na[i] = a[i];
	na[n] = x;
	return na;
}

patAllNames(out: array of string, p: ref Node): array of string
{
	if(p == nil)
		return out;
	case p.k {
	NK_IDENT =>
		if(len p.s >= 5 && p.s[0:5] == "$parg")
			return out;
		if(p.s != "")
			out = appendname(out, len out, p.s);
		return out;
	NK_ARRAY =>
		for(i := 0; i < p.n; i++)
			if(p.kids[i] != nil)
				out = patAllNames(out, p.kids[i]);
		return out;
	NK_OBJECT =>
		for(i := 0; i < p.n; i++)
			if(p.kids[i] != nil)
				out = patAllNames(out, p.kids[i].a);
		return out;
	NK_PROP or NK_ASSIGN or NK_REST =>
		return patAllNames(out, p.a);
	}
	return out;
}

patBadStrict(p: ref Node): int
{
	if(p == nil)
		return 0;
	case p.k {
	NK_IDENT =>
		if(len p.s >= 5 && p.s[0:5] == "$parg")
			return 0;
		return badstrictname(p.s);
	NK_ARRAY or NK_OBJECT =>
		for(i := 0; i < p.n; i++)
			if(p.kids[i] != nil &&
			   patBadStrict(p.kids[i]) != 0)
				return 1;
		return 0;
	NK_PROP or NK_ASSIGN or NK_REST =>
		return patBadStrict(p.a);
	}
	return 0;
}

checkPatternExprs(p: ref Node, strict: int): string
{
	if(p == nil)
		return "";
	case p.k {
	NK_ASSIGN =>
		e1 := checkNode(p.b, strict);
		if(e1 != "")
			return e1;
		return checkPatternExprs(p.a, strict);
	NK_ARRAY =>
		for(i := 0; i < p.n; i++){
			e2 := checkPatternExprs(p.kids[i], strict);
			if(e2 != "")
				return e2;
		}
		return "";
	NK_OBJECT =>
		for(i := 0; i < p.n; i++){
			if(p.kids[i] == nil)
				continue;
			e3 := checkPatternExprs(p.kids[i].a, strict);
			if(e3 != "")
				return e3;
		}
		return "";
	NK_PROP or NK_REST =>
		return checkPatternExprs(p.a, strict);
	}
	return "";
}

checkFuncNode(fd: ref Node, outerstrict: int, ismethod: int): string
{
	strict: int;
	body: ref Node;
	pnames: array of string;
	seen: array of string;
	nonsimple: int;
	i: int;
	kid: ref Node;
	nm: string;
	strict = outerstrict;
	body = fd.a;
	hassu := 0;
	if(body != nil && body.k == NK_BLOCK){
		for(di := 0; di < body.n; di++){
			st := body.kids[di];
			if(st == nil || st.k != NK_STR)
				break;
			if(isUseStrictNode(st)){
				strict = 1;
				hassu = 1;
			}
		}
	}
	if(fd.k == NK_FUNC && ismethod == 0 &&
	   fd.s != "" && strict != 0 && badstrictname(fd.s) != 0)
		return "SyntaxError: Unexpected eval or arguments in strict mode";
	pnames = nil;
	nonsimple = 0;
	for(i = 0; i < fd.n; i++){
		kid = fd.kids[i];
		if(kid == nil)
			continue;
		if(kid.a != nil)
			nonsimple = 1;
		if(kid.iv == 1){
			nonsimple = 1;
			if(i != fd.n - 1)
				return "SyntaxError: rest parameter must be last formal parameter";
		}
		if(len kid.s >= 5 && kid.s[0:5] == "$parg"){
			if(kid.a != nil &&
			   (kid.a.k == NK_ARRAY || kid.a.k == NK_OBJECT))
				nonsimple = 1;
			pnames = patAllNames(pnames, kid.a);
			e9 := checkPatternExprs(kid.a, strict);
			if(e9 != "")
				return e9;
		}else{
			if(kid.s != "")
				pnames = appendname(pnames,
					len pnames, kid.s);
			if(kid.a != nil && kid.a.k == NK_ASSIGN){
				e8 := checkNode(kid.a.b, strict);
				if(e8 != "")
					return e8;
			}
		}
	}
	if(hassu != 0 && nonsimple != 0)
		return "SyntaxError: illegal 'use strict' directive in function with non-simple parameter list";
	seen = nil;
	for(i = 0; i < len pnames; i++){
		nm = pnames[i];
		if(strict != 0 && badstrictname(nm) != 0)
			return "SyntaxError: Unexpected eval or arguments in strict mode";
		if(namein(seen, len seen, nm) != 0){
			if(strict != 0 || fd.k == NK_ARROW ||
			   nonsimple != 0 || ismethod != 0)
				return "SyntaxError: duplicate parameter name";
		}else
			seen = addname(seen, len seen, nm);
	}
	if(body != nil && body.k == NK_BLOCK){
		lnames := lexNames(body, 1);
		lseen: array of string = nil;
		for(i = 0; i < len lnames; i++){
			nm = lnames[i];
			if(namein(seen, len seen, nm) != 0)
				return "SyntaxError: redeclaration of " + nm;
			if(namein(lseen, len lseen, nm) != 0)
				return "SyntaxError: redeclaration of " + nm;
			lseen = addname(lseen, len lseen, nm);
		}
	}
	return checkNode(body, strict);
}

checkClassNode(cn: ref Node, outerstrict: int): string
{
	if(cn == nil)
		return "";
	if(cn.s != "" && outerstrict != 0 &&
	   badstrictname(cn.s) != 0)
		return "SyntaxError: Unexpected eval or arguments in strict mode";
	if(cn.a != nil){
		e1 := checkNode(cn.a, 1);
		if(e1 != "")
			return e1;
	}
	for(i := 0; i < cn.n; i++){
		el := cn.kids[i];
		if(el == nil)
			continue;
		if((el.iv & CE_FIELD) != 0){
			if(el.a != nil && (el.iv & CE_COMPUTED) != 0){
				e2 := checkNode(el.a, 1);
				if(e2 != "")
					return e2;
			}
			if(el.b != nil){
				e3 := checkNode(el.b, 1);
				if(e3 != "")
					return e3;
			}
		}else if((el.iv & CE_SBLOCK) != 0){
			e4 := checkNode(el.a, 1);
			if(e4 != "")
				return e4;
		}else if(el.b != nil){
			e5 := checkFuncNode(el.b, 1, 1);
			if(e5 != "")
				return e5;
			if((el.iv & CE_COMPUTED) != 0 && el.a != nil){
				e6 := checkNode(el.a, 1);
				if(e6 != "")
					return e6;
			}
		}
	}
	return "";
}

hasTopReturn(n: ref Node): int
{
	if(n == nil)
		return 0;
	case n.k {
	NK_RETURN =>
		return 1;
	NK_FUNC or NK_ARROW or NK_CLASSDECL or NK_CLASS =>
		return 0;
	}
	if(hasTopReturn(n.a) != 0)
		return 1;
	if(hasTopReturn(n.b) != 0)
		return 1;
	if(hasTopReturn(n.c) != 0)
		return 1;
	if(hasTopReturn(n.d) != 0)
		return 1;
	if(n.kids != nil)
		for(i := 0; i < len n.kids; i++)
			if(hasTopReturn(n.kids[i]) != 0)
				return 1;
	return 0;
}

checkBlockDecls(blk: ref Node, strict: int): string
{
	names: array of string = nil;
	kinds: array of int = nil;
	nn := 0;
	for(i := 0; i < blk.n; i++){
		k := blk.kids[i];
		if(k == nil)
			continue;
		if(k.k == NK_VAR && k.s != "var"){
			for(j := 0; j < k.n; j++){
				d := k.kids[j];
				if(d == nil)
					continue;
				dn := d.s;
				if(dn == "")
					continue;
				for(q := 0; q < nn; q++)
					if(names[q] == dn)
						return "SyntaxError: redeclaration of " + dn;
				na := array[nn + 1] of string;
				nk := array[nn + 1] of int;
				for(q = 0; q < nn; q++){
					na[q] = names[q];
					nk[q] = kinds[q];
				}
				na[nn] = dn;
				nk[nn] = 0;
				names = na;
				kinds = nk;
				nn++;
			}
		}else if(k.k == NK_CLASSDECL){
			if(k.s == "")
				continue;
			for(q := 0; q < nn; q++)
				if(names[q] == k.s)
					return "SyntaxError: redeclaration of " + k.s;
			na2 := array[nn + 1] of string;
			nk2 := array[nn + 1] of int;
			for(q = 0; q < nn; q++){
				na2[q] = names[q];
				nk2[q] = kinds[q];
			}
			na2[nn] = k.s;
			nk2[nn] = 0;
			names = na2;
			kinds = nk2;
			nn++;
		}else if(k.k == NK_FUNCDECL){
			dn2 := k.s;
			if(k.d != nil)
				dn2 = k.d.s;
			if(dn2 == "")
				continue;
			found := -1;
			for(q := 0; q < nn; q++)
				if(names[q] == dn2)
					found = q;
			if(found >= 0){
				if(kinds[found] == 0 || strict != 0)
					return "SyntaxError: redeclaration of " + dn2;
			}else{
				na3 := array[nn + 1] of string;
				nk3 := array[nn + 1] of int;
				for(q = 0; q < nn; q++){
					na3[q] = names[q];
					nk3[q] = kinds[q];
				}
				na3[nn] = dn2;
				nk3[nn] = 1;
				names = na3;
				kinds = nk3;
				nn++;
			}
		}
	}
	return "";
}

# collect direct lexical declarations of a statement list; kinds: 0 non-func, 1 func
lexListEE(lst: ref Node, funcbody: int, names: array of string,
          kinds: array of int): (array of string, array of int)
{
	if(lst == nil)
		return (names, kinds);
	for(i := 0; i < lst.n; i++){
		k := lst.kids[i];
		if(k == nil)
			continue;
		if(k.k == NK_VAR && k.s != "var"){
			for(j := 0; j < k.n; j++){
				d := k.kids[j];
				if(d == nil)
					continue;
				if(d.a != nil &&
				   (d.a.k == NK_ARRAY ||
				    d.a.k == NK_OBJECT)){
					pn := patAllNames(nil, d.a);
					for(pi := 0; pi < len pn; pi++){
						nn := len names;
						na := array[nn + 1] of string;
						nk := array[nn + 1] of int;
						for(q := 0; q < nn; q++){
							na[q] = names[q];
							nk[q] = kinds[q];
						}
						na[nn] = pn[pi];
						nk[nn] = 0;
						names = na;
						kinds = nk;
					}
				}else if(d.s != ""){
					nn2 := len names;
					na2 := array[nn2 + 1] of string;
					nk2 := array[nn2 + 1] of int;
					for(q := 0; q < nn2; q++){
						na2[q] = names[q];
						nk2[q] = kinds[q];
					}
					na2[nn2] = d.s;
					nk2[nn2] = 0;
					names = na2;
					kinds = nk2;
				}
			}
		}else if(k.k == NK_CLASSDECL){
			if(k.s != ""){
				nn3 := len names;
				na3 := array[nn3 + 1] of string;
				nk3 := array[nn3 + 1] of int;
				for(q := 0; q < nn3; q++){
					na3[q] = names[q];
					nk3[q] = kinds[q];
				}
				na3[nn3] = k.s;
				nk3[nn3] = 0;
				names = na3;
				kinds = nk3;
			}
		}else if(k.k == NK_FUNCDECL && funcbody == 0){
			if(k.s != ""){
				nn4 := len names;
				na4 := array[nn4 + 1] of string;
				nk4 := array[nn4 + 1] of int;
				for(q := 0; q < nn4; q++){
					na4[q] = names[q];
					nk4[q] = kinds[q];
				}
				na4[nn4] = k.s;
				if(k.a != nil &&
				   (k.a.iv & (F_GEN | F_ASYNC)) != 0)
					nk4[nn4] = 2;
				else
					nk4[nn4] = 1;
				names = na4;
				kinds = nk4;
			}
		}
	}
	return (names, kinds);
}

varNodeEE(n: ref Node, out: array of string): array of string
{
	if(n == nil)
		return out;
	case n.k {
	NK_VAR =>
		if(n.s == "var")
			for(i := 0; i < n.n; i++){
				d := n.kids[i];
				if(d == nil)
					continue;
				if(d.a != nil &&
				   (d.a.k == NK_ARRAY ||
				    d.a.k == NK_OBJECT))
					out = patAllNames(out, d.a);
				else if(d.s != "")
					out = appendname(out,
						len out, d.s);
			}
	NK_FUNCDECL or NK_CLASSDECL or NK_FUNC or NK_ARROW =>
		return out;
	NK_BLOCK or NK_PROGRAM =>
		for(i := 0; i < n.n; i++)
			out = varNodeEE(n.kids[i], out);
	NK_IF =>
		out = varNodeEE(n.b, out);
		out = varNodeEE(n.c, out);
	NK_WHILE or NK_DOWHILE or NK_WITH =>
		out = varNodeEE(n.b, out);
	NK_FOR or NK_FORIN =>
		out = varNodeEE(n.a, out);
		out = varNodeEE(n.d, out);
	NK_TRY =>
		out = varNodeEE(n.a, out);
		out = varNodeEE(n.b, out);
		out = varNodeEE(n.c, out);
	NK_SWITCH =>
		for(i := 0; i < n.n; i++)
			out = varNodeEE(n.kids[i], out);
	NK_CASE =>
		for(i := 0; i < n.n; i++)
			out = varNodeEE(n.kids[i], out);
	NK_LABEL =>
		out = varNodeEE(n.a, out);
	NK_EXPORT =>
		if(n.a != nil)
			out = varNodeEE(n.a, out);
	}
	return out;
}

varListEE(lst: ref Node, directFuncs: int, out: array of string): array of string
{
	if(lst == nil)
		return out;
	for(i := 0; i < lst.n; i++){
		k := lst.kids[i];
		if(k == nil)
			continue;
		if(k.k == NK_FUNCDECL){
			if(directFuncs != 0 && k.s != "")
				out = appendname(out, len out, k.s);
			continue;
		}
		out = varNodeEE(k, out);
	}
	return out;
}

checkListEE(lst: ref Node, funcbody: int, strict: int): string
{
	lnames: array of string;
	lkinds: array of int;
	(lnames, lkinds) = lexListEE(lst, funcbody, nil, nil);
	vnames := varListEE(lst, funcbody, nil);
	for(i := 0; i < len lnames; i++){
		nm := lnames[i];
		for(j := i + 1; j < len lnames; j++){
			if(lnames[j] != nm)
				continue;
			if(funcbody == 0 && strict == 0 &&
			   lkinds[i] == 1 && lkinds[j] == 1)
				continue;
			return "SyntaxError: redeclaration of " + nm;
		}
		for(j = 0; j < len vnames; j++)
			if(vnames[j] == nm)
				return "SyntaxError: redeclaration of " + nm;
	}
	return "";
}

checkCaseEE(sw: ref Node, strict: int): string
{
	lnames: array of string = nil;
	lkinds: array of int = nil;
	vnames: array of string = nil;
	for(ci := 0; ci < sw.n; ci++){
		cs := sw.kids[ci];
		if(cs == nil)
			continue;
		(lnames, lkinds) = lexListEE(cs, 0, lnames, lkinds);
		for(j := 0; j < cs.n; j++){
			ck := cs.kids[j];
			if(ck == nil)
				continue;
			if(ck.k == NK_FUNCDECL)
				continue;
			vnames = varNodeEE(ck, vnames);
		}
	}
	for(i := 0; i < len lnames; i++){
		nm := lnames[i];
		for(j := i + 1; j < len lnames; j++){
			if(lnames[j] != nm)
				continue;
			if(strict == 0 && lkinds[i] == 1 &&
			   lkinds[j] == 1)
				continue;
			return "SyntaxError: redeclaration of " + nm;
		}
		for(j = 0; j < len vnames; j++)
			if(vnames[j] == nm)
				return "SyntaxError: redeclaration of " + nm;
	}
	return "";
}

checkLabels(n: ref Node, active: array of string): string
{
	if(n == nil)
		return "";
	case n.k {
	NK_LABEL =>
		if(namein(active, len active, n.s) != 0)
			return "SyntaxError: duplicate label " + n.s;
		na := appendname(active, len active, n.s);
		return checkLabels(n.a, na);
	NK_FUNC or NK_ARROW =>
		return checkLabels(n.a, nil);
	NK_FUNCDECL =>
		return checkLabels(n.a, nil);
	NK_CLASS or NK_CLASSDECL =>
		return checkLabels(n.a, nil);
	}
	e := checkLabels(n.a, active);
	if(e != "")
		return e;
	e = checkLabels(n.b, active);
	if(e != "")
		return e;
	e = checkLabels(n.c, active);
	if(e != "")
		return e;
	e = checkLabels(n.d, active);
	if(e != "")
		return e;
	if(n.kids != nil)
		for(i := 0; i < len n.kids; i++){
			e = checkLabels(n.kids[i], active);
			if(e != "")
				return e;
		}
	return "";
}

checkNode(n: ref Node, strict: int): string
{
	if(n == nil)
		return "";
	case n.k {
	NK_BLOCK =>
		ebc := checkListEE(n, n.fb, strict);
		if(ebc != "")
			return ebc;
		for(i := 0; i < n.n; i++){
			ek := checkNode(n.kids[i], strict);
			if(ek != "")
				return ek;
		}
		return "";
	NK_PROGRAM =>
		ebcp := checkListEE(n, 1, strict);
		if(ebcp != "")
			return ebcp;
		for(i := 0; i < n.n; i++){
			ekp := checkNode(n.kids[i], strict);
			if(ekp != "")
				return ekp;
		}
		return "";
	NK_SWITCH =>
		esw := checkCaseEE(n, strict);
		if(esw != "")
			return esw;
		eex := checkNode(n.a, strict);
		if(eex != "")
			return eex;
		for(i := 0; i < n.n; i++){
			ekc := checkNode(n.kids[i], strict);
			if(ekc != "")
				return ekc;
		}
		return "";
	NK_IDENT =>
		if(strict != 0 && n.s != "eval" && n.s != "arguments" &&
		   badstrictname(n.s) != 0)
			return "SyntaxError: reserved word as identifier";
		return "";
	NK_NUM =>
		if(strict != 0 && len n.s >= 2 && n.s[0] == '0' &&
		   n.s[1] >= '0' && n.s[1] <= '9')
			return "SyntaxError: octal literals are not allowed in strict mode";
		return "";
	NK_STR =>
		if(strict != 0 && (n.iv & 1) != 0)
			return "SyntaxError: octal escape sequences are not allowed in strict mode";
		return "";
	NK_WITH =>
		if(strict != 0)
			return "SyntaxError: strict mode code may not include a with statement";
		e0 := checkNode(n.a, strict);
		if(e0 != "")
			return e0;
		return checkNode(n.b, strict);
	NK_FUNC =>
		return checkFuncNode(n, strict, (n.iv & F_METHOD) != 0);
	NK_ARROW =>
		return checkFuncNode(n, strict, 1);
	NK_FUNCDECL =>
		return checkFuncNode(n.a, strict, 0);
	NK_CLASS =>
		return checkClassNode(n, strict);
	NK_CLASSDECL =>
		return checkClassNode(n.a, strict);
	NK_LABEL =>
		if(strict != 0 && badstrictname(n.s) != 0)
			return "SyntaxError: Unexpected reserved word as label";
		if(strict != 0 && n.iv == 1)
			return "SyntaxError: function declaration in labeled statement";
		return checkNode(n.a, strict);
	NK_IF =>
		if(strict != 0 && n.iv != 0)
			return "SyntaxError: function declaration in if statement";
		eif := checkNode(n.a, strict);
		if(eif != "")
			return eif;
		eif = checkNode(n.b, strict);
		if(eif != "")
			return eif;
		return checkNode(n.c, strict);
	NK_TRY =>
		if(n.d != nil){
			if(strict != 0 && patBadStrict(n.d) != 0)
				return "SyntaxError: Unexpected eval or arguments in strict mode";
			if(strict != 0 && (n.d.k == NK_ARRAY ||
			   n.d.k == NK_OBJECT) && n.iv >= 0 &&
			   n.iv < len catchStart){
				for(ci0 := catchStart[n.iv];
				    ci0 < catchStart[n.iv] + catchN[n.iv];
				    ci0++)
					if(ci0 < len catchOrig &&
					   badstrictname(catchOrig[ci0]) != 0)
						return "SyntaxError: Unexpected eval or arguments in strict mode";
			}
			cpn: array of string = nil;
			if((n.d.k == NK_ARRAY || n.d.k == NK_OBJECT) &&
			   n.iv >= 0 && n.iv < len catchStart){
				for(ci3 := catchStart[n.iv];
				    ci3 < catchStart[n.iv] + catchN[n.iv];
				    ci3++)
					if(ci3 < len catchOrig)
						cpn = appendname(cpn,
							len cpn,
							catchOrig[ci3]);
			}else
				cpn = patAllNames(nil, n.d);
			for(ci1 := 0; ci1 < len cpn; ci1++)
				for(cj1 := ci1 + 1; cj1 < len cpn; cj1++)
					if(cpn[ci1] == cpn[cj1])
						return "SyntaxError: duplicate catch binding";
			if(n.b != nil){
				cln: array of string;
				clk: array of int;
				(cln, clk) = lexListEE(n.b, 0, nil, nil);
				for(ci2 := 0; ci2 < len cpn; ci2++)
					for(cj2 := 0; cj2 < len cln; cj2++)
						if(cpn[ci2] == cln[cj2])
							return "SyntaxError: redeclaration of " +
								cpn[ci2];
			}
		}
		e1 := checkNode(n.a, strict);
		if(e1 != "")
			return e1;
		e2 := checkNode(n.b, strict);
		if(e2 != "")
			return e2;
		return checkNode(n.c, strict);
	NK_VAR =>
		for(i := 0; i < n.n; i++){
			d := n.kids[i];
			if(d == nil)
				continue;
			if(d.a != nil && (d.a.k == NK_ARRAY ||
			   d.a.k == NK_OBJECT || d.a.k == NK_REST ||
			   d.a.k == NK_ASSIGN)){
				if(strict != 0 && patBadStrict(d.a) != 0)
					return "SyntaxError: Unexpected eval or arguments in strict mode";
				e3 := checkPatternExprs(d.a, strict);
				if(e3 != "")
					return e3;
			}else if(strict != 0 && d.s != "" &&
			        badstrictname(d.s) != 0)
				return "SyntaxError: Unexpected eval or arguments in strict mode";
			if(d.b != nil){
				e4 := checkNode(d.b, strict);
				if(e4 != "")
					return e4;
			}
		}
		return "";
	NK_OBJECT or NK_ARRAY =>
		if(n.dup != 0 && n.asg == 0)
			return "SyntaxError: duplicate __proto__ property";
		eobj := checkNode(n.a, strict);
		if(eobj != "")
			return eobj;
		eobj2 := checkNode(n.b, strict);
		if(eobj2 != "")
			return eobj2;
		eobj3 := checkNode(n.c, strict);
		if(eobj3 != "")
			return eobj3;
		eobj4 := checkNode(n.d, strict);
		if(eobj4 != "")
			return eobj4;
		if(n.kids != nil)
			for(k0 := 0; k0 < len n.kids; k0++){
				ek0 := checkNode(n.kids[k0], strict);
				if(ek0 != "")
					return ek0;
			}
		return "";
	NK_FORIN =>
		if(strict != 0 && n.a != nil){
			if(n.a.k == NK_IDENT &&
			   badstrictname(n.a.s) != 0)
				return "SyntaxError: Unexpected eval or arguments in strict mode";
			if((n.a.k == NK_ARRAY || n.a.k == NK_OBJECT) &&
			   patBadStrict(n.a) != 0)
				return "SyntaxError: Unexpected eval or arguments in strict mode";
			if(n.a.k == NK_CALL)
				return "SyntaxError: invalid for-in/of left side";
		}
		if(n.s == "in" && n.a != nil &&
		   n.a.k == NK_VAR && n.a.s == "var"){
			for(fi := 0; fi < n.a.n; fi++){
				d := n.a.kids[fi];
				if(d == nil || d.b == nil)
					continue;
				if(strict != 0 ||
				   (d.a != nil &&
				    (d.a.k == NK_ARRAY ||
				     d.a.k == NK_OBJECT)))
					return "SyntaxError: initializer in for-in";
			}
		}
		efa := checkNode(n.a, strict);
		if(efa != "")
			return efa;
		efb := checkNode(n.b, strict);
		if(efb != "")
			return efb;
		efc := checkNode(n.d, strict);
		if(efc != "")
			return efc;
		return "";
	NK_ASSIGN =>
		if(n.a != nil && n.a.k == NK_CALL &&
		   (strict != 0 || n.a.gl != 0 || n.s == "&&=" ||
		    n.s == "||=" || n.s == "??="))
			return "SyntaxError: invalid assignment target";
		if(strict != 0 && n.a != nil){
			if(n.a.k == NK_IDENT &&
			   badstrictname(n.a.s) != 0)
				return "SyntaxError: Unexpected eval or arguments in strict mode";
			if((n.a.k == NK_ARRAY || n.a.k == NK_OBJECT) &&
			   patBadStrict(n.a) != 0)
				return "SyntaxError: Unexpected eval or arguments in strict mode";
		}
		e5 := checkNode(n.a, strict);
		if(e5 != "")
			return e5;
		return checkNode(n.b, strict);
	NK_PRE or NK_POST =>
		if(strict != 0 && n.a != nil && n.a.k == NK_CALL)
			return "SyntaxError: invalid update target";
		if(strict != 0 && n.a != nil && n.a.k == NK_IDENT &&
		   badstrictname(n.a.s) != 0)
			return "SyntaxError: Unexpected eval or arguments in strict mode";
		return checkNode(n.a, strict);
	NK_UN =>
		if(n.s == "delete" && n.a != nil &&
		   n.a.k == NK_PRIVMEMBER)
			return "SyntaxError: delete of private member";
		if(n.s == "delete" && strict != 0 &&
		   n.a != nil && n.a.k == NK_IDENT)
			return "SyntaxError: delete of an unqualified identifier in strict mode";
		return checkNode(n.a, strict);
	}
	e6 := checkNode(n.a, strict);
	if(e6 != "")
		return e6;
	e7 := checkNode(n.b, strict);
	if(e7 != "")
		return e7;
	e8 := checkNode(n.c, strict);
	if(e8 != "")
		return e8;
	e9 := checkNode(n.d, strict);
	if(e9 != "")
		return e9;
	if(n.kids != nil)
		for(i := 0; i < len n.kids; i++){
			ek := checkNode(n.kids[i], strict);
			if(ek != "")
				return ek;
		}
	return "";
}

# check that every private name use is declared by an enclosing class
privcontains(env: array of string, en: int, name: string): int
{
	for(i := 0; i < en; i++)
		if(env[i] == name)
			return 1;
	return 0;
}

checkPrivs(n: ref Node, env: array of string, en: int): string
{
	if(n == nil)
		return "";
	case n.k {
	NK_PRIVMEMBER =>
		if(privcontains(env, en, n.s) == 0 &&
		   evalprivhas(n.s) == 0)
			return "SyntaxError: private name not declared";
		return checkPrivs(n.a, env, en);
	NK_IDENT =>
		if(len n.s > 1 && n.s[0] == '#' &&
		   privcontains(env, en, n.s) == 0 &&
		   evalprivhas(n.s) == 0)
			return "SyntaxError: private name not declared";
		return "";
	NK_CLASSDECL =>
		return checkPrivs(n.a, env, en);
	NK_CLASS =>
		cnt := 0;
		for(i := 0; i < n.n; i++){
			e := n.kids[i];
			if(e != nil && (e.iv & CE_PRIVATE) != 0)
				cnt++;
		}
		nen := en + cnt;
		nenv := array[nen + 1] of string;
		for(i = 0; i < en; i++)
			nenv[i] = env[i];
		idx := en;
		for(i = 0; i < n.n; i++){
			e := n.kids[i];
			if(e != nil && (e.iv & CE_PRIVATE) != 0){
				nenv[idx] = e.s;
				idx++;
			}
		}
		e1 := checkPrivs(n.a, env, en);
		if(e1 != "")
			return e1;
		for(i = 0; i < n.n; i++){
			e := n.kids[i];
			if(e == nil)
				continue;
			if((e.iv & CE_COMPUTED) != 0){
				e2 := checkPrivs(e.a, nenv, nen);
				if(e2 != "")
					return e2;
			}
			e3 := checkPrivs(e.b, nenv, nen);
			if(e3 != "")
				return e3;
		}
		return "";
	}
	e1 := checkPrivs(n.a, env, en);
	if(e1 != "")
		return e1;
	e2 := checkPrivs(n.b, env, en);
	if(e2 != "")
		return e2;
	e3 := checkPrivs(n.c, env, en);
	if(e3 != "")
		return e3;
	e4 := checkPrivs(n.d, env, en);
	if(e4 != "")
		return e4;
	if(n.kids != nil)
		for(i := 0; i < len n.kids; i++){
			e5 := checkPrivs(n.kids[i], env, en);
			if(e5 != "")
				return e5;
		}
	return "";
}

labelFuncEnd(n: ref Node): ref Node
{
	for(q := n; q != nil && q.k == NK_LABEL; q = q.a)
		if(q.a != nil && q.a.k == NK_FUNCDECL)
			return q.a;
	if(n != nil && n.k == NK_FUNCDECL)
		return n;
	return nil;
}

unwrapLabels(n: ref Node): ref Node
{
	if(n == nil)
		return nil;
	if(n.k == NK_LABEL){
		q := labelFuncEnd(n);
		if(q != nil)
			return unwrapLabels(q);
		n.a = unwrapLabels(n.a);
		return n;
	}
	n.a = unwrapLabels(n.a);
	n.b = unwrapLabels(n.b);
	n.c = unwrapLabels(n.c);
	n.d = unwrapLabels(n.d);
	if(n.kids != nil)
		for(i := 0; i < len n.kids; i++)
			n.kids[i] = unwrapLabels(n.kids[i]);
	return n;
}

# ---------------- code generation ----------------

ctrlpush(c: ref CC, isloop: int)
{
	na := array[c.nctrl + 1] of Ctrl;
	for(i := 0; i < c.nctrl; i++)
		na[i] = c.ctrls[i];
	na[c.nctrl].bps = nil;
	na[c.nctrl].nbp = 0;
	na[c.nctrl].cps = nil;
	na[c.nctrl].ncp = 0;
	na[c.nctrl].ctarget = 0;
	na[c.nctrl].isloop = isloop;
	na[c.nctrl].islabel = 0;
	na[c.nctrl].label = "";
	na[c.nctrl].labels = nil;
	na[c.nctrl].nlabels = 0;
	if(isloop != 0 && c.npendlabels > 0){
		na[c.nctrl].labels = c.pendlabels;
		na[c.nctrl].nlabels = c.npendlabels;
		c.pendlabels = nil;
		c.npendlabels = 0;
	}
	c.ctrls = na;
	c.nctrl++;
}

ctrlpushlabel(c: ref CC, label: string)
{
	ctrlpush(c, 0);
	c.ctrls[c.nctrl - 1].islabel = 1;
	c.ctrls[c.nctrl - 1].label = label;
}

ctrllabmatch(c: ref CC, k: int, label: string): int
{
	if(c.ctrls[k].label == label)
		return 1;
	for(i := 0; i < c.ctrls[k].nlabels; i++)
		if(c.ctrls[k].labels[i] == label)
			return 1;
	return 0;
}

ctrlbrk(c: ref CC, label: string)
{
	k := -1;
	for(j := c.nctrl - 1; j >= 0; j--){
		if(label != ""){
			if(c.ctrls[j].islabel != 0 &&
			   c.ctrls[j].label == label){
				k = j;
				break;
			}
		}else if(c.ctrls[j].islabel == 0){
			k = j;
			break;
		}
	}
	if(k < 0){
		c.err = "SyntaxError: illegal break statement";
		return;
	}
	emitExitFin(c, k, 0);
	pos := emitjump(c, "goto");
	na := array[c.ctrls[k].nbp + 1] of int;
	for(i := 0; i < c.ctrls[k].nbp; i++)
		na[i] = c.ctrls[k].bps[i];
	na[c.ctrls[k].nbp] = pos;
	c.ctrls[k].bps = na;
	c.ctrls[k].nbp++;
}

ctrlcont(c: ref CC, label: string)
{
	ok := 0;
	for(k := c.nctrl - 1; k >= 0; k--)
		if(c.ctrls[k].isloop != 0 &&
		   (label == "" || ctrllabmatch(c, k, label))){
			emitExitFin(c, k, 1);
			pos := emitjump(c, "goto");
			na := array[c.ctrls[k].ncp + 1] of int;
			for(i := 0; i < c.ctrls[k].ncp; i++)
				na[i] = c.ctrls[k].cps[i];
			na[c.ctrls[k].ncp] = pos;
			c.ctrls[k].cps = na;
			c.ctrls[k].ncp++;
			ok = 1;
			break;
		}
	if(ok == 0)
		c.err = "SyntaxError: illegal continue statement";
}

ctrlpop(c: ref CC)
{
	if(c.nctrl <= 0) return;
	k := c.nctrl - 1;
	for(i := 0; i < c.ctrls[k].nbp; i++)
		patch(c, c.ctrls[k].bps[i]);
	if(c.ctrls[k].isloop != 0)
		for(i = 0; i < c.ctrls[k].ncp; i++){
			pos := c.ctrls[k].cps[i];
			off := c.ctrls[k].ctarget - pos;
			c.code[pos] = byte (off & 255);
			c.code[pos+1] = byte ((off >> 8) & 255);
			c.code[pos+2] = byte ((off >> 16) & 255);
			c.code[pos+3] = byte ((off >> 24) & 255);
		}
	c.nctrl--;
}

emitdynset(c: ref CC, name: string)
{
	if(c.iseval == 0 || c.strict != 0)
		return;
	emitopatom(c, "get_var", atomid(rc, "__dyndef"));
	pushstr(c, name);
	loadName(c, name);
	emitop(c, "call2");
	emitop(c, "drop");
}

emitdynfunc(c: ref CC, name: string)
{
	if(c.iseval == 0)
		return;
	emitopatom(c, "get_var", atomid(rc, "__dyngfn"));
	pushstr(c, name);
	loadName(c, name);
	emitop(c, "call2");
	emitop(c, "drop");
}

emitAnnexCopy(c: ref CC, n: ref Node)
{
	nmx := n.s;
	if(n.d != nil)
		nmx = n.d.s;
	emitopatom(c, "get_var", atomid(rc, "__dynsetvar"));
	pushstr(c, nmx);
	loadName(c, n.s);
	emitop(c, "call2");
	emitop(c, "drop");
}

scriptMark(n: ref Node)
{
	if(n == nil || n.k != NK_PROGRAM)
		return;
	for(i := 0; i < n.n; i++){
		k := n.kids[i];
		if(k == nil)
			continue;
		if(k.k == NK_VAR && (k.s == "let" || k.s == "const"))
			k.gl = 1;
		else if(k.k == NK_CLASSDECL)
			k.gl = 1;
	}
}

scriptAddDecl(nm: string, kind: int, names: array of string,
              kinds: array of int, nn: int): (array of string, array of int, int)
{
	na := array[nn + 1] of string;
	nk := array[nn + 1] of int;
	for(i := 0; i < nn; i++){
		na[i] = names[i];
		nk[i] = kinds[i];
	}
	na[nn] = nm;
	nk[nn] = kind;
	return (na, nk, nn + 1);
}

emitScriptPrelude(c: ref CC, prog: ref Node)
{
	names: array of string = nil;
	kinds: array of int = nil;
	nn := 0;
	for(i := 0; i < prog.n; i++){
		st := prog.kids[i];
		if(st == nil)
			continue;
		if(st.k == NK_VAR){
			kind := 0;
			if(st.s == "let")
				kind = 2;
			else if(st.s == "const")
				kind = 3;
			for(j := 0; j < st.n; j++){
				d := st.kids[j];
				if(d == nil)
					continue;
				if(d.a != nil &&
				   (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT)){
					pn := patAllNames(nil, d.a);
					for(pi := 0; pi < len pn; pi++)
						(names, kinds, nn) =
							scriptAddDecl(pn[pi],
							    kind, names,
							    kinds, nn);
				}else if(d.s != "")
					(names, kinds, nn) =
						scriptAddDecl(d.s, kind,
						    names, kinds, nn);
			}
		}else if(st.k == NK_FUNCDECL && st.s != "")
			(names, kinds, nn) = scriptAddDecl(st.s, 1,
				names, kinds, nn);
		else if(st.k == NK_CLASSDECL && st.s != "")
			(names, kinds, nn) = scriptAddDecl(st.s, 2,
				names, kinds, nn);
	}
	for(i2 := 0; i2 < nn; i2++){
		emitopatom(c, "get_var", atomid(rc, "__scrcheck"));
		pushstr(c, names[i2]);
		emitop(c, "push_i32");
		emit32(c, kinds[i2]);
		emitop(c, "call2");
		emitop(c, "drop");
	}
	for(i3 := 0; i3 < nn; i3++){
		if(kinds[i3] < 2)
			continue;
		emitopatom(c, "get_var", atomid(rc, "__glxdef"));
		pushstr(c, names[i3]);
		emitop(c, "push_i32");
		if(kinds[i3] == 2)
			emit32(c, 1);
		else
			emit32(c, 0);
		emitop(c, "call2");
		emitop(c, "drop");
	}
}

genStmts(c: ref CC, n: ref Node)
{
	if(n == nil) return;
	(hu, hw) := usingScan(n);
	uc: UsingCtx;
	if(hu != 0)
		uc = usingBegin(c, hw);
	for(i := 0; i < n.n && c.err == ""; i++)
		gen(c, n.kids[i]);
	if(hu != 0)
		usingEnd(c, uc);
}

usingScan(n: ref Node): (int, int)
{
	if(n == nil)
		return (0, 0);
	has := 0;
	haw := 0;
	for(i := 0; i < n.n; i++){
		k := n.kids[i];
		if(k == nil)
			continue;
		if(k.k == NK_VAR && k.usingk != 0){
			has = 1;
			if(k.usingk == 2)
				haw = 1;
		}
	}
	return (has, haw);
}

usingAwaitCheck(c: ref CC)
{
	emitop(c, "dup");
	emitop(c, "is_undefined");
	jskip := emitjump(c, "if_true");
	emitop(c, "await");
	emitop(c, "drop");
	jdone := emitjump(c, "goto");
	patch(c, jskip);
	emitop(c, "drop");
	patch(c, jdone);
}

UsingCtx: adt {
	stk:	int;
	catchpos:	int;
	fc:	ref FinCtx;
	haw:	int;
};

usingBegin(c: ref CC, haw: int): UsingCtx
{
	u: UsingCtx;
	u.haw = haw;
	u.stk = newtemp(c);
	emitopatom(c, "get_var", atomid(rc, "__using_new"));
	emitop(c, "call");
	emit16(c, 0);
	putloc(c, u.stk);
	emitop(c, "catch");
	u.catchpos = c.ncode;
	emit32(c, 0);
	fc := ref FinCtx;
	fc.d = c.nctrl;
	fc.pos = nil;
	fc.npos = 0;
	fc.inbody = 0;
	fc.foruse = 0;
	fc.usemarker = 1;
	fc.forlevel = c.nfor;
	fc.itclose = 0;
	fc.loopidx = -1;
	fc.dropmarker = 0;
	pushfin(c, fc);
	u.fc = fc;
	na := array[c.nuse + 1] of int;
	nb := array[c.nuse + 1] of int;
	for(i := 0; i < c.nuse; i++){
		na[i] = c.usel[i];
		nb[i] = c.usea[i];
	}
	na[c.nuse] = u.stk;
	nb[c.nuse] = haw;
	c.usel = na;
	c.usea = nb;
	c.nuse++;
	return u;
}

usingEnd(c: ref CC, u: UsingCtx)
{
	emitop(c, "drop");
	emitop(c, "undefined");
	gp := emitgosub(c);
	addfinpos(u.fc, gp);
	emitop(c, "drop");
	jend := emitjump(c, "goto");
	patchto(c, u.catchpos, c.ncode);
	errl := newtemp(c);
	putloc(c, errl);
	emitopatom(c, "get_var", atomid(rc, "__using_dispose_err"));
	getloc(c, u.stk);
	getloc(c, errl);
	emitop(c, "call");
	emit16(c, 2);
	if(u.haw != 0)
		usingAwaitCheck(c);
	else
		emitop(c, "drop");
	getloc(c, errl);
	emitop(c, "throw");
	lfin := c.ncode;
	for(i := 0; i < u.fc.npos; i++)
		patchto(c, u.fc.pos[i], lfin);
	emitopatom(c, "get_var", atomid(rc, "__using_dispose"));
	getloc(c, u.stk);
	emitop(c, "call");
	emit16(c, 1);
	if(u.haw != 0)
		usingAwaitCheck(c);
	else
		emitop(c, "drop");
	emitop(c, "ret");
	patch(c, jend);
	if(c.nfin > 0)
		c.nfin--;
	if(c.nuse > 0)
		c.nuse--;
}

emitUsingAdd(c: ref CC, name: string, isasync: int)
{
	if(c.nuse <= 0)
		return;
	emitopatom(c, "get_var", atomid(rc, "__using_add"));
	getloc(c, c.usel[c.nuse - 1]);
	loadName(c, name);
	if(isasync != 0)
		emitop(c, "push_true");
	else
		emitop(c, "push_false");
	emitop(c, "call");
	emit16(c, 3);
	emitop(c, "drop");
}

emitYieldStar(c: ref CC)
{
	isasync := c.isasyncgen != 0;
	if(isasync)
		emitop(c, "for_await_of_start");
	else
		emitop(c, "for_of_start");
	emitop(c, "drop");
	emitop(c, "undefined");
	emitop(c, "undefined");
	loop := c.ncode;
	emitop(c, "iterator_next");
	if(isasync)
		emitop(c, "await");
	emitop(c, "iterator_check_object");
	emitopatom(c, "get_field2", atomid(rc, "done"));
	jnext := emitjump(c, "if_true");
	lyield := c.ncode;
	if(isasync){
		emitopatom(c, "get_field", atomid(rc, "value"));
		emitop(c, "async_yield_star");
	}else
		emitop(c, "yield_star");
	emitop(c, "dup");
	jreturn := emitjump(c, "if_true");
	emitop(c, "drop");
	emitjumpback(c, "goto", loop);
	patch(c, jreturn);
	emitop(c, "push_i32");
	emit32(c, 2);
	emitop(c, "strict_eq");
	jthrow := emitjump(c, "if_true");
	if(isasync)
		emitop(c, "await");
	emitop(c, "iterator_call");
	emitb(c, 0);
	jreturn1 := emitjump(c, "if_true");
	if(isasync)
		emitop(c, "await");
	emitop(c, "iterator_check_object");
	emitopatom(c, "get_field2", atomid(rc, "done"));
	jy2 := emitjump(c, "if_false");
	patchto(c, jy2, lyield);
	emitopatom(c, "get_field", atomid(rc, "value"));
	patch(c, jreturn1);
	emitop(c, "nip");
	emitop(c, "nip");
	emitop(c, "nip");
	if(c.nfin > 0){
		ysr := newtemp(c);
		putloc(c, ysr);
		emitExitFin(c, -1, 0);
		getloc(c, ysr);
	}
	if(isasync)
		emitop(c, "await");
	emitop(c, "return_async");
	patch(c, jthrow);
	emitop(c, "iterator_call");
	emitb(c, 1);
	jthrow1 := emitjump(c, "if_true");
	if(isasync)
		emitop(c, "await");
	emitop(c, "iterator_check_object");
	emitopatom(c, "get_field2", atomid(rc, "done"));
	jy3 := emitjump(c, "if_false");
	patchto(c, jy3, lyield);
	jend := emitjump(c, "goto");
	patch(c, jthrow1);
	emitop(c, "iterator_call");
	emitb(c, 2);
	jthrow2 := emitjump(c, "if_true");
	if(isasync)
		emitop(c, "await");
	patch(c, jthrow2);
	emitop(c, "throw_error");
	emit32(c, atomid(rc, "<iterator>"));
	emitb(c, 4);
	patch(c, jend);
	patch(c, jnext);
	emitopatom(c, "get_field", atomid(rc, "value"));
	emitop(c, "nip");
	emitop(c, "nip");
	emitop(c, "nip");
}

# an eval program's completion value: constructs whose specification returns
# NormalCompletion(undefined) when their sub-completion is empty start from
# undefined, and the statements they run update the local as they execute
cptreset(c: ref CC)
{
	if(c.retloc >= 0){
		emitop(c, "undefined");
		putloc(c, c.retloc);
	}
}

tailOnlyInbody(c: ref CC): int
{
	for(j := c.nfin - 1; j >= 0; j--){
		fc := c.fins[j];
		if(fc.dropmarker != 0 || fc.itclose != 0 ||
		   fc.foruse != 0 || fc.inbody == 0)
			return 0;
	}
	return 1;
}

emitReturnVal(c: ref CC, ex: ref Node)
{
	reordered := 0;
	if(c.nfin > 0 && tailOnlyInbody(c) != 0){
		# the only cleanup is dropping pending finally return
		# addresses, which has no observable effect: drop them first
		# so a call in the return expression stays in tail position
		for(j := 0; j < c.nfin; j++)
			emitop(c, "drop");
		reordered = 1;
	}
	if(ex != nil)
		genExpr(c, ex);
	else
		emitop(c, "undefined");
	if(c.isasyncgen != 0 && ex != nil)
		emitop(c, "await");
	if(c.nfin > 0 && reordered == 0){
		rt := newtemp(c);
		putloc(c, rt);
		emitExitFin(c, -1, 0);
		getloc(c, rt);
	}
	if(c.derivedctor != 0){
		emitop(c, "dup");
		emitop(c, "undefined");
		emitop(c, "strict_eq");
		jfn := emitjump(c, "if_false");
		emitop(c, "drop");
		if(c.thislocal >= 0){
			emitop(c, "get_loc_checkthis");
			emit16(c, c.thislocal);
		}else
			loadName(c, "this");
		patch(c, jfn);
	}
	emitop(c, "return");
}

gen(c: ref CC, n: ref Node)
{
	if(n == nil || c.err != "") return;
	case n.k {
	NK_PROGRAM =>
		genStmts(c, n);
	NK_BLOCK =>
		c.blockdepth++;
		pushBlockAliases(c, n);
		if(n.iv > 0)
			pushLexAliases(c, n.iv - 1);
		(hub, hwb) := usingScan(n);
		ucb: UsingCtx;
		if(hub != 0)
			ucb = usingBegin(c, hwb);
		oldhf := c.hoistfn;
		c.hoistfn = 1;
		for(i := 0; i < n.n && c.err == ""; i++)
			if(n.kids[i] != nil &&
			   n.kids[i].k == NK_FUNCDECL)
				gen(c, n.kids[i]);
		c.hoistfn = oldhf;
		for(i = 0; i < n.n && c.err == ""; i++){
			if(n.kids[i] == nil)
				continue;
			if(n.kids[i].k == NK_FUNCDECL){
				if(n.kids[i].iv == 1)
					emitAnnexCopy(c, n.kids[i]);
				continue;
			}
			gen(c, n.kids[i]);
		}
		if(hub != 0)
			usingEnd(c, ucb);
		if(n.iv > 0)
			popLexAliases(c, n.iv - 1);
		popBlockAliases(c, n);
		c.blockdepth--;
	NK_EMPTY =>
		;
	NK_VAR =>
		if(n.gl != 0){
			for(i := 0; i < n.n; i++){
				d := n.kids[i];
				if(d.a != nil &&
				   (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT)){
					if(d.b == nil)
						continue;
					genExpr(c, d.b);
					tp1 := newtemp(c);
					putloc(c, tp1);
					c.bindglx = 1;
					genBind(c, d.a, tp1);
					c.bindglx = 0;
					continue;
				}
				if(d.b != nil){
					if(d.b.k == NK_CLASS && d.b.s == "" &&
					   d.s != "")
						pendingclassname = d.s;
					genExpr(c, d.b);
					infername(c, d.b, d.s);
				}else
					emitop(c, "undefined");
				tp0 := newtemp(c);
				putloc(c, tp0);
				emitopatom(c, "get_var",
					atomid(rc, "__glxset"));
				pushstr(c, d.s);
				getloc(c, tp0);
				emitop(c, "call2");
				emitop(c, "drop");
				if(n.usingk != 0)
					emitUsingAdd(c, d.s,
						n.usingk == 2);
			}
		}else for(i := 0; i < n.n; i++){
			d := n.kids[i];
			if(d.a != nil &&
			   (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT)){
				if(d.b == nil)
					continue;
				genExpr(c, d.b);
				tp0 := newtemp(c);
				putloc(c, tp0);
				genBind(c, d.a, tp0);
				if(n.s == "var" && c.scripteval == 0)
					emitPatDyn(c, d.a);
				continue;
			}
			if(d.b != nil){
				if(useWith(c, d.s)){
					wvb := newtemp(c);
					wvk := newtemp(c);
					wvv := newtemp(c);
					emitWithRef(c, d.s);
					putloc(c, wvk);
					putloc(c, wvb);
					if(d.b.k == NK_CLASS &&
					   d.b.s == "" && d.s != "")
						pendingclassname = d.s;
					genExpr(c, d.b);
					infername(c, d.b, d.s);
					putloc(c, wvv);
					getloc(c, wvb);
					getloc(c, wvk);
					getloc(c, wvv);
					emitop(c, "put_ref_value");
					continue;
				}
				if(d.b.k == NK_CLASS && d.b.s == "" &&
				   d.s != "")
					pendingclassname = d.s;
				genExpr(c, d.b);
				infername(c, d.b, d.s);
				if(n.s == "var")
					storeName(c, d.s, 0);
				else
					storeNameInit(c, d.s, 0);
				if(n.s == "var" && c.scripteval == 0)
					emitdynset(c, d.s);
			}else if(n.s != "var"){
				emitop(c, "undefined");
				storeNameInit(c, d.s, 0);
			}
			if(n.usingk != 0)
				emitUsingAdd(c, d.s, n.usingk == 2);
		}
	NK_FUNCDECL =>
		fv := genFunc(c, n.a);
		cp := addcp(c, fv);
		emitop(c, "fclosure");
		emit32(c, cp);
		if(c.iseval != 0 &&
		   (c.strict == 0 || c.scripteval != 0) &&
		   c.blockdepth == 0 && n.iv == 0){
			tt := newtemp(c);
			putloc(c, tt);
			emitopatom(c, "get_var",
				atomid(rc, "__dyngfn"));
			pushstr(c, n.s);
			getloc(c, tt);
			emitop(c, "call2");
			emitop(c, "drop");
		}else{
			storeNameInit(c, n.s, 0);
			if(n.iv == 1){
				# the lexical function binding is hoisted; the
				# Annex B copy to the variable environment occurs
				# when the declaration is evaluated
				if(c.hoistfn == 0)
					emitAnnexCopy(c, n);
			}else if(c.blockdepth == 0 && c.strict == 0)
				emitdynfunc(c, n.s);
		}
	NK_CLASSDECL =>
		if(n.gl != 0){
			genExpr(c, n.a);
			tt := newtemp(c);
			putloc(c, tt);
			emitopatom(c, "get_var",
				atomid(rc, "__glxset"));
			pushstr(c, n.s);
			getloc(c, tt);
			emitop(c, "call2");
			emitop(c, "drop");
		}else{
			genExpr(c, n.a);
			storeNameInit(c, n.s, 0);
		}
	NK_IF =>
		cptreset(c);
		genExpr(c, n.a);
		jf := emitjump(c, "if_false");
		gen(c, n.b);
		if(n.c != nil){
			jend := emitjump(c, "goto");
			patch(c, jf);
			gen(c, n.c);
			patch(c, jend);
		}else
			patch(c, jf);
	NK_WHILE =>
		cptreset(c);
		top := c.ncode;
		ctrlpush(c, 1);
		c.ctrls[c.nctrl - 1].ctarget = top;
		genExpr(c, n.a);
		jf := emitjump(c, "if_false");
		gen(c, n.b);
		emitjumpback(c, "goto", top);
		patch(c, jf);
		ctrlpop(c);
	NK_DOWHILE =>
		cptreset(c);
		top := c.ncode;
		ctrlpush(c, 1);
		gen(c, n.b);
		c.ctrls[c.nctrl - 1].ctarget = c.ncode;
		genExpr(c, n.a);
		emitjumpback(c, "if_true", top);
		ctrlpop(c);
	NK_WITH =>
		cptreset(c);
		wsl := addwithlocal(c);
		genExpr(c, n.a);
		emitop(c, "to_object");
		putloc(c, wsl);
		pushwith(c, wsl);
		gen(c, n.b);
		c.nwith--;
	NK_FOR =>
		cptreset(c);
		if(n.iv > 0)
			pushLexAliases(c, n.iv - 1);
		hasfu := 0;
		fuc: UsingCtx;
		if(n.a != nil && n.a.k == NK_VAR && n.a.usingk != 0){
			hasfu = 1;
			fuc = usingBegin(c, n.a.usingk == 2);
			c.fins[c.nfin - 1].foruse = 1;
			c.fins[c.nfin - 1].d = c.nctrl;
		}
		if(n.a != nil){
			if(n.a.k == NK_VAR)
				gen(c, n.a);
			else{
				genExpr(c, n.a);
				emitop(c, "drop");
			}
		}
		closeLexHead(c, n.a);
		top := c.ncode;
		ctrlpush(c, 1);
		jf := -1;
		if(n.b != nil){
			genExpr(c, n.b);
			jf = emitjump(c, "if_false");
		}
		gen(c, n.d);
		c.ctrls[c.nctrl-1].ctarget = c.ncode;
		closeLexHead(c, n.a);
		if(n.c != nil){
			genExpr(c, n.c);
			emitop(c, "drop");
		}
		emitjumpback(c, "goto", top);
		if(jf >= 0) patch(c, jf);
		if(hasfu != 0)
			usingEnd(c, fuc);
		ctrlpop(c);
		if(n.iv > 0)
			popLexAliases(c, n.iv - 1);
	NK_FORIN =>
		genForIn(c, n);
	NK_RETURN =>
		if(n.a != nil && n.a.k == NK_COND &&
		   n.a.paren == 0){
			cn := n.a;
			cptreset(c);
			genExpr(c, cn.a);
			jfc := emitjump(c, "if_false");
			emitReturnVal(c, cn.b);
			patch(c, jfc);
			emitReturnVal(c, cn.c);
			return;
		}
		emitReturnVal(c, n.a);
	NK_BREAK =>
		ctrlbrk(c, n.s);
	NK_CONTINUE =>
		ctrlcont(c, n.s);
	NK_THROW =>
		genExpr(c, n.a);
		emitop(c, "throw");
	NK_TRY =>
		genTry(c, n);
	NK_SWITCH =>
		genSwitch(c, n);
	NK_LABEL =>
		ctrlpushlabel(c, n.s);
		savedpl := c.npendlabels;
		if(loopislabels(n.a) != 0)
			addpendlabel(c, n.s);
		gen(c, n.a);
		c.npendlabels = savedpl;
		ctrlpop(c);
	NK_SEQ =>
		for(i := 0; i < n.n; i++)
			gen(c, n.kids[i]);
	* =>
		genExpr(c, n);
		if(c.retloc >= 0){
			emitop(c, "dup");
			putloc(c, c.retloc);
			emitop(c, "drop");
		}else
			emitop(c, "drop");
	}
}

# expression statements in eval programs return their value;
# handled by the wrapper (see genEvalBody).
optAddJ(c: ref CC, pos: int)
{
	na := array[c.optjn + 1] of int;
	for(i := 0; i < c.optjn; i++)
		na[i] = c.optj[i];
	na[c.optjn] = pos;
	c.optj = na;
	c.optjn++;
}

optCheckVal(c: ref CC)
{
	emitop(c, "dup");
	emitop(c, "is_undefined_or_null");
	jok := emitjump(c, "if_false");
	emitop(c, "drop");
	if(optshifttrue != 0)
		emitop(c, "push_true");
	else
		emitop(c, "undefined");
	jf := emitjump(c, "goto");
	optAddJ(c, jf);
	patch(c, jok);
}

optCheckMethod(c: ref CC)
{
	emitop(c, "dup");
	emitop(c, "is_undefined_or_null");
	jok := emitjump(c, "if_false");
	emitop(c, "drop");
	emitop(c, "drop");
	if(optshifttrue != 0)
		emitop(c, "push_true");
	else
		emitop(c, "undefined");
	jf := emitjump(c, "goto");
	optAddJ(c, jf);
	patch(c, jok);
}

genOptExpr(c: ref CC, n: ref Node)
{
	if(n == nil)
		return;
	if(n.opt == 0){
		genExpr(c, n);
		return;
	}
	case n.k {
	NK_MEMBER =>
		if(n.a != nil && n.a.k == NK_SUPER){
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			emitopatom(c, "push_atom_value",
				atomid(rc, n.s));
			emitop(c, "get_super_value");
			return;
		}
		genOptExpr(c, n.a);
		if(n.ohere != 0)
			optCheckVal(c);
		emitopatom(c, "get_field", atomid(rc, n.s));
	NK_INDEX =>
		if(n.a != nil && n.a.k == NK_SUPER){
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			genExpr(c, n.b);
			emitop(c, "get_super_value");
			return;
		}
		genOptExpr(c, n.a);
		if(n.ohere != 0)
			optCheckVal(c);
		genExpr(c, n.b);
		emitop(c, "get_array_el");
	NK_CALL =>
		genOptCall(c, n);
	NK_PRIVMEMBER =>
		genOptExpr(c, n.a);
		if(n.ohere != 0)
			optCheckVal(c);
		pk := pkind(c, n.s);
		if(pk == 0 && evalprivhas(n.s) != 0){
			putloc(c, c.t0);
			emitopatom(c, "get_var",
				atomid(rc, "__privget"));
			getloc(c, c.t0);
			emitPrivBind(c, n.s);
			emitop(c, "call2");
		}else if((pk & 1) != 0){
			loadName(c, n.s);
			emitop(c, "get_private_field");
		}else if((pk & 2) != 0){
			loadName(c, n.s);
			emitop(c, "check_brand");
			emitop(c, "nip");
		}else if((pk & 4) != 0){
			loadName(c, n.s + " <g>");
			emitop(c, "check_brand");
			emitop(c, "call_method");
			emit16(c, 0);
		}else if((pk & 8) != 0){
			loadName(c, n.s + " <s>");
			emitop(c, "check_brand");
			emitopatom(c, "throw_error",
				atomid(rc, "private getter is undefined"));
			emitb(c, 0);
		}else{
			c.err = "unsupported private member";
		}
	* =>
		genExpr(c, n);
	}
}

genOptCall(c: ref CC, n: ref Node)
{
	callee := n.a;
	if(callee != nil && callee.k == NK_MEMBER &&
	   callee.a != nil && callee.a.k == NK_SUPER){
		loadThisChecked(c);
		emitHome(c);
		emitop(c, "get_super");
		emitopatom(c, "push_atom_value", atomid(rc, callee.s));
		emitop(c, "get_array_el");
		if(n.ohere != 0)
			optCheckMethod(c);
		if(hasspread(n) != 0){
			emitop(c, "swap");
			genArgsArray(c, n);
			emitop(c, "apply");
			emit16(c, 0);
			return;
		}
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(callee != nil && callee.k == NK_INDEX &&
	   callee.a != nil && callee.a.k == NK_SUPER){
		loadThisChecked(c);
		emitHome(c);
		emitop(c, "get_super");
		genExpr(c, callee.b);
		emitop(c, "get_array_el");
		if(n.ohere != 0)
			optCheckMethod(c);
		if(hasspread(n) != 0){
			emitop(c, "swap");
			genArgsArray(c, n);
			emitop(c, "apply");
			emit16(c, 0);
			return;
		}
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(callee != nil && (callee.k == NK_MEMBER ||
	   callee.k == NK_INDEX)){
		if(callee.k == NK_MEMBER){
			if(callee.opt != 0)
				genOptExpr(c, callee.a);
			else
				genExpr(c, callee.a);
			if(callee.ohere != 0)
				optCheckVal(c);
			emitopatom(c, "get_field2",
				atomid(rc, callee.s));
		}else{
			if(callee.opt != 0)
				genOptExpr(c, callee.a);
			else
				genExpr(c, callee.a);
			if(callee.ohere != 0)
				optCheckVal(c);
			genExpr(c, callee.b);
			emitop(c, "get_array_el2");
		}
		if(n.ohere != 0)
			optCheckMethod(c);
		if(hasspread(n) != 0){
			emitop(c, "swap");
			genArgsArray(c, n);
			emitop(c, "apply");
			emit16(c, 0);
			return;
		}
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(callee != nil && callee.opt != 0)
		genOptExpr(c, callee);
	else
		genExpr(c, callee);
	if(n.ohere != 0)
		optCheckVal(c);
	if(hasspread(n) != 0){
		emitop(c, "undefined");
		genArgsArray(c, n);
		emitop(c, "apply");
		emit16(c, 0);
		return;
	}
	for(i := 0; i < n.n; i++)
		genExpr(c, n.kids[i]);
	emitop(c, "call");
	emit16(c, n.n);
}

genOptChain(c: ref CC, n: ref Node)
{
	oldj := c.optj;
	oldn := c.optjn;
	c.optj = nil;
	c.optjn = 0;
	genOptExpr(c, n);
	for(i := 0; i < c.optjn; i++)
		patch(c, c.optj[i]);
	c.optj = oldj;
	c.optjn = oldn;
}

genExpr(c: ref CC, n: ref Node)
{
	if(n == nil || c.err != "") return;
	if(n.opt != 0 && (n.k == NK_MEMBER || n.k == NK_INDEX ||
	   n.k == NK_CALL || n.k == NK_PRIVMEMBER)){
		genOptChain(c, n);
		return;
	}
	case n.k {
	NK_NUM =>
		if(n.n == 2){
			emitopatom(c, "get_var", atomid(rc, " <big>"));
			pushstr(c, n.s);
			emitop(c, "call1");
		}else if(n.n == 1 && n.iv >= -1 && n.iv <= 7 && real n.iv == n.rv){
			if(n.iv == -1) emitop(c, "push_minus1");
			else emitop(c, "push_" + sys->sprint("%d", n.iv));
		}else if(n.n == 1 && real n.iv == n.rv){
			emitop(c, "push_i32");
			emit32(c, n.iv);
		}else{
			v: JsRead->V;
			v.tag = JsRead->VREAL;
			v.r = n.rv;
			cp := addcp(c, v);
			emitop(c, "push_const");
			emit32(c, cp);
		}
	NK_STR =>
		v: JsRead->V;
		v.tag = JsRead->VSTR;
		v.s = n.s;
		cp := addcp(c, v);
		emitop(c, "push_const");
		emit32(c, cp);
	NK_REGEX =>
		pushstr(c, n.s);
		fls := "";
		if((n.iv & 1) != 0) fls += "g";
		if((n.iv & 2) != 0) fls += "i";
		if((n.iv & 4) != 0) fls += "m";
		if((n.iv & 8) != 0) fls += "s";
		if((n.iv & 16) != 0) fls += "u";
		if((n.iv & 32) != 0) fls += "y";
		if((n.iv & 64) != 0) fls += "d";
		if((n.iv & 256) != 0) fls += "v";
		pushstr(c, fls);
		emitop(c, "regexp");
	NK_NULL => emitop(c, "null");
	NK_TRUE => emitop(c, "push_true");
	NK_FALSE => emitop(c, "push_false");
	NK_THIS =>
		if(c.thislocal >= 0){
			emitop(c, "get_loc_checkthis");
			emit16(c, c.thislocal);
		}else if(c.isarrow != 0)
			loadName(c, "this");
		else
			emitop(c, "push_this");
	NK_IDENT =>
		loadName(c, n.s);
	NK_TMPL =>
		emitopatom(c, "get_var", atomid(rc, " <tmpl>"));
		genExpr(c, n.a);
		genExpr(c, n.b);
		emitop(c, "push_i32");
		emit32(c, n.iv);
		emitop(c, "call3");
	NK_VOID =>
		emitop(c, "undefined");
	NK_AWAIT =>
		genExpr(c, n.a);
		emitop(c, "await");
	NK_YIELD =>
		if(n.iv == 1){
			if(n.a != nil)
				genExpr(c, n.a);
			else
				emitop(c, "undefined");
			emitYieldStar(c);
		}else{
			if(n.a != nil)
				genExpr(c, n.a);
			else
				emitop(c, "undefined");
			if(c.isasyncgen != 0)
				emitop(c, "await");
			emitop(c, "yield");
			jy := emitjump(c, "if_false");
			if(c.isasyncgen != 0)
				emitop(c, "await");
			if(c.nfin > 0){
				yrt := newtemp(c);
				putloc(c, yrt);
				emitExitFin(c, -1, 0);
				getloc(c, yrt);
			}
			if(c.geniters > 0){
				yrt2 := newtemp(c);
				putloc(c, yrt2);
				for(gi := 0; gi < c.geniters; gi++)
					emitop(c, "iterator_close");
				getloc(c, yrt2);
			}
			emitop(c, "return_async");
			patch(c, jy);
		}
	NK_NEWTARGET =>
		loadName(c, " <newtarget>");
	NK_SUPER =>
		c.err = "unexpected super";
	NK_CLASS =>
		genClass(c, n);
	NK_FIELDINIT =>
		loadName(c, " <fields>");
		emitop(c, "dup");
		jf := emitjump(c, "if_false");
		if(c.thislocal >= 0){
			emitop(c, "get_loc_checkthis");
			emit16(c, c.thislocal);
		}else
			loadName(c, "this");
		emitop(c, "swap");
		emitop(c, "call_method");
		emit16(c, 0);
		patch(c, jf);
	NK_SUPERCALL =>
		genCall(c, n);
	NK_PRIVMEMBER =>
		pk := pkind(c, n.s);
		if(pk == 0 && evalprivhas(n.s) != 0){
			emitopatom(c, "get_var", atomid(rc, "__privget"));
			genExpr(c, n.a);
			emitPrivBind(c, n.s);
			emitop(c, "call2");
			return;
		}
		genExpr(c, n.a);
		if((pk & 1) != 0){
			loadName(c, n.s);
			emitop(c, "get_private_field");
		}else if((pk & 2) != 0){
			loadName(c, n.s);
			emitop(c, "check_brand");
			emitop(c, "nip");
		}else if((pk & 4) != 0){
			loadName(c, n.s + " <g>");
			emitop(c, "check_brand");
			emitop(c, "call_method");
			emit16(c, 0);
		}else if((pk & 8) != 0){
			loadName(c, n.s + " <s>");
			emitop(c, "check_brand");
			emitopatom(c, "throw_error",
				atomid(rc, "private getter is undefined"));
			emitb(c, 0);
		}else{
			c.err = "unsupported private member";
		}
	NK_ARROW =>
		fv := genFunc(c, n);
		cp := addcp(c, fv);
		emitop(c, "fclosure");
		emit32(c, cp);
	NK_ARRAY =>
		if(hasspread(n) != 0)
			genArgsArray(c, n);
		else if(n.n > 128){
			emitop(c, "array_from");
			emit16(c, 0);
			emitop(c, "push_0");
			for(i := 0; i < n.n; i++){
				if(n.kids[i] == nil)
					emitop(c, "undefined");
				else
					genExpr(c, n.kids[i]);
				emitop(c, "define_array_el");
				emitop(c, "inc");
			}
			emitop(c, "drop");
			for(i = 0; i < n.n; i++)
				if(n.kids[i] == nil){
					emitop(c, "dup");
					pushstr(c, sys->sprint("%d", i));
					emitop(c, "delete");
					emitop(c, "drop");
				}
		}else{
			for(i := 0; i < n.n; i++){
				if(n.kids[i] == nil)
					emitop(c, "undefined");
				else
					genExpr(c, n.kids[i]);
			}
			emitop(c, "array_from");
			emit16(c, n.n);
			for(i = 0; i < n.n; i++)
				if(n.kids[i] == nil){
					emitop(c, "dup");
					pushstr(c, sys->sprint("%d", i));
					emitop(c, "delete");
					emitop(c, "drop");
				}
		}
	NK_OBJECT =>
		emitop(c, "object");
		for(i := 0; i < n.n; i++){
			p := n.kids[i];
			if(p.k == NK_SPREAD){
				genExpr(c, p.a);
				emitop(c, "undefined");
				emitop(c, "copy_data_properties");
				emitb(c, 6);
				emitop(c, "drop");
				emitop(c, "drop");
				continue;
			}
			if((p.iv & OF_SHORTHAND_DEFAULT) != 0){
				c.err = "SyntaxError: invalid shorthand property initializer";
				return;
			}
			if((p.iv & OF_METHOD) != 0){
				kind := 0;
				if((p.iv & OF_GET) != 0)
					kind = 1;
				else if((p.iv & OF_SET) != 0)
					kind = 2;
				fl := kind | 4;
				mv := genFunc(c, p.b);
				if((p.iv & OF_COMPUTED) != 0){
					genExpr(c, p.c);
					emitop(c, "to_propkey");
					pushfunc(c, mv);
					emitop(c, "define_method_computed");
					emitb(c, fl);
				}else{
					pushfunc(c, mv);
					emitopatom(c, "define_method",
						atomid(rc, p.s));
					emitb(c, fl);
				}
			}else if((p.iv & OF_COMPUTED) != 0){
				genExpr(c, p.c);
				emitop(c, "to_propkey");
				genExpr(c, p.a);
				emitop(c, "define_method_computed");
				emitb(c, 12);
			}else if(p.s == "__proto__" &&
			   (p.iv & OF_COLON) != 0){
				genExpr(c, p.a);
				emitop(c, "set_proto");
			}else{
				genExpr(c, p.a);
				infername(c, p.a, p.s);
				emitopatom(c, "define_field",
					atomid(rc, p.s));
			}
		}
	NK_MEMBER =>
		if(n.a.k == NK_SUPER){
			if((evallow & EV_SUPERPROP) == 0){
				c.err = "SyntaxError: super property not allowed";
				return;
			}
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			emitopatom(c, "push_atom_value", atomid(rc, n.s));
			emitop(c, "get_super_value");
		}else{
			genExpr(c, n.a);
			emitopatom(c, "get_field", atomid(rc, n.s));
		}
	NK_INDEX =>
		if(n.a.k == NK_SUPER){
			if((evallow & EV_SUPERPROP) == 0){
				c.err = "SyntaxError: super property not allowed";
				return;
			}
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			genExpr(c, n.b);
			emitop(c, "get_super_value");
		}else{
			genExpr(c, n.a);
			genExpr(c, n.b);
			emitop(c, "get_array_el");
		}
	NK_CALL =>
		genCall(c, n);
	NK_DIMPORT =>
		genExpr(c, n.a);
		if(n.b != nil)
			genExpr(c, n.b);
		else
			emitop(c, "undefined");
		if(n.iv == 1)
			emitop(c, "import_defer");
		else if(n.iv == 2)
			emitop(c, "import_source");
		else
			emitop(c, "import");
	NK_IMPORTMETA =>
		emitop(c, "special_object");
		emitb(c, 6);
	NK_NEW =>
		genNew(c, n);
	NK_FUNC =>
		fv := genFunc(c, n);
		cp := addcp(c, fv);
		emitop(c, "fclosure");
		emit32(c, cp);
	NK_UN =>
		genUnary(c, n);
	NK_PRE =>
		genUpdate(c, n, 1);
	NK_POST =>
		genUpdate(c, n, 0);
	NK_LOGIC =>
		genLogical(c, n);
	NK_BIN =>
		if(n.s == "&&" || n.s == "||" || n.s == "??"){
			genLogical(c, n);
			return;
		}
		if(n.s == "in" && n.a != nil && n.a.k == NK_IDENT &&
		   len n.a.s > 0 && n.a.s[0] == '#'){
			if(pkind(c, n.a.s) == 0 &&
			   evalprivhas(n.a.s) != 0){
				emitopatom(c, "get_var",
					atomid(rc, "__privin"));
				genExpr(c, n.b);
				emitPrivBind(c, n.a.s);
				emitop(c, "call2");
				return;
			}
			genExpr(c, n.b);
			genExpr(c, n.a);
			emitop(c, "private_in");
			return;
		}
		genExpr(c, n.a);
		genExpr(c, n.b);
		op := binop(n.s);
		if(op == "")
			c.err = "unsupported operator " + n.s;
		else
			emitop(c, op);
	NK_ASSIGN =>
		genAssign(c, n);
	NK_COND =>
		genExpr(c, n.a);
		jf := emitjump(c, "if_false");
		genExpr(c, n.b);
		jend := emitjump(c, "goto");
		patch(c, jf);
		genExpr(c, n.c);
		patch(c, jend);
	NK_SEQ =>
		for(i := 0; i < n.n; i++){
			genExpr(c, n.kids[i]);
			if(i + 1 < n.n)
				emitop(c, "drop");
		}
	* =>
		c.err = "unsupported expression";
	}
}

binop(s: string): string
{
	if(s == "+") return "add";
	if(s == "-") return "sub";
	if(s == "*") return "mul";
	if(s == "/") return "div";
	if(s == "%") return "mod";
	if(s == "**") return "pow";
	if(s == "<<") return "shl";
	if(s == ">>") return "sar";
	if(s == ">>>") return "shr";
	if(s == "&") return "and";
	if(s == "|") return "or";
	if(s == "^") return "xor";
	if(s == "<") return "lt";
	if(s == "<=") return "lte";
	if(s == ">") return "gt";
	if(s == ">=") return "gte";
	if(s == "==") return "eq";
	if(s == "!=") return "neq";
	if(s == "===") return "strict_eq";
	if(s == "!==") return "strict_neq";
	if(s == "in") return "in";
	if(s == "instanceof") return "instanceof";
	return "";
}

genLogical(c: ref CC, n: ref Node)
{
	genExpr(c, n.a);
	emitop(c, "dup");
	if(n.s == "&&")
		j := emitjump(c, "if_false");
	else if(n.s == "||")
		j = emitjump(c, "if_true");
	else{
		emitop(c, "is_undefined_or_null");
		j = emitjump(c, "if_false");
	}
	emitop(c, "drop");
	genExpr(c, n.b);
	patch(c, j);
}

emitjump(c: ref CC, name: string): int
{
	emitop(c, name);
	pos := c.ncode;
	emit32(c, 0);
	return pos;
}

emitjumpback(c: ref CC, name: string, target: int)
{
	emitop(c, name);
	pos := c.ncode;
	emit32(c, 0);
	c.code[pos] = byte ((target - pos) & 255);
	c.code[pos+1] = byte (((target - pos) >> 8) & 255);
	c.code[pos+2] = byte (((target - pos) >> 16) & 255);
	c.code[pos+3] = byte (((target - pos) >> 24) & 255);
}

patchto(c: ref CC, pos: int, target: int)
{
	off := target - pos;
	c.code[pos] = byte (off & 255);
	c.code[pos+1] = byte ((off >> 8) & 255);
	c.code[pos+2] = byte ((off >> 16) & 255);
	c.code[pos+3] = byte ((off >> 24) & 255);
}

patch(c: ref CC, pos: int)
{
	off := c.ncode - pos;
	c.code[pos] = byte (off & 255);
	c.code[pos+1] = byte ((off >> 8) & 255);
	c.code[pos+2] = byte ((off >> 16) & 255);
	c.code[pos+3] = byte ((off >> 24) & 255);
}

emitMakeStaticRef(c: ref CC, name: string)
{
	(k, idx) := resolve(c, name);
	case k {
	1 =>
		emitopatom(c, "make_arg_ref", atomid(rc, name));
		emit16(c, idx);
	2 =>
		emitopatom(c, "make_loc_ref", atomid(rc, name));
		emit16(c, idx + c.nparam);
	3 =>
		emitopatom(c, "make_var_ref_ref",
			atomid(rc, name));
		emit16(c, idx);
	* =>
		emitopatom(c, "make_var_ref", atomid(rc, name));
	}
}

emitWithRef(c: ref CC, name: string)
{
	if(useWith(c, name)){
		wl := c.withs[c.nwith - 1];
		getloc(c, wl);
		emitop(c, "with_make_ref");
		emit32(c, atomid(rc, name));
		pos := c.ncode;
		emit32(c, 0);
		emitb(c, 1);
		emitMakeStaticRef(c, name);
		patchto(c, pos, c.ncode);
		return;
	}
	emitMakeStaticRef(c, name);
}

loadName(c: ref CC, name: string)
{
	if(!useWith(c, name)){
		loadNameCore(c, name);
		return;
	}
	wl := c.withs[c.nwith - 1];
	getloc(c, wl);
	emitop(c, "with_get_var");
	emit32(c, atomid(rc, name));
	pos := c.ncode;
	emit32(c, 0);
	emitb(c, 1);
	loadNameCore(c, name);
	patchto(c, pos, c.ncode);
}

loadNameCore(c: ref CC, name: string)
{
	(k, idx) := resolve(c, name);
	case k {
	0 =>
		if(c.evaldyn != 0){
			emitopatom(c, "get_var", atomid(rc, "__dynget"));
			pushstr(c, name);
			emitop(c, "call1");
		}else
			emitopatom(c, "get_var", atomid(rc, name));
	1 =>
		if(idx < 4){
			emitop(c, "get_arg" + sys->sprint("%d", idx));
		}else{
			emitop(c, "get_arg");
			emit16(c, idx);
		}
		if(c.paramtdz != 0)
			emit_tdzcheck(c, name);
	2 =>
		li := idx + c.nparam;
		if(li < 4)
			emitop(c, "get_loc" + sys->sprint("%d", li));
		else{
			emitop(c, "get_loc");
			emit16(c, li);
		}
		if(islex(c, c.vars[idx]))
			emit_tdzcheck(c, dispname(c, name));
	3 =>
		if(c.evaldyn != 0){
			emitopatom(c, "get_var", atomid(rc, "__dynget"));
			pushstr(c, dispname(c, name));
			emitop(c, "call1");
		}else if(idx < 4)
			emitop(c, "get_var_ref" + sys->sprint("%d", idx));
		else{
			emitop(c, "get_var_ref");
			emit16(c, idx);
		}
	4 =>
		emitopatom(c, "get_var", atomid(rc, "__dynget"));
		pushstr(c, name);
		emitop(c, "call1");
	}
}

# keep = 1 means leave the assigned value on the stack
storeName(c: ref CC, name: string, keep: int)
{
	storeName2(c, name, keep, 0);
}

# declaration binding initialization may write an uninitialized lexical cell
storeNameInit(c: ref CC, name: string, keep: int)
{
	storeName2(c, name, keep, 1);
}

storeName2(c: ref CC, name: string, keep: int, init: int)
{
	if(!useWith(c, name)){
		storeNameCore(c, name, keep, init);
		return;
	}
	if(keep != 0)
		emitop(c, "dup");
	wl := c.withs[c.nwith - 1];
	getloc(c, wl);
	emitop(c, "with_put_var");
	emit32(c, atomid(rc, name));
	pos := c.ncode;
	emit32(c, 0);
	emitb(c, 1);
	storeNameCore(c, name, 0, init);
	patchto(c, pos, c.ncode);
}

storeNameCore(c: ref CC, name: string, keep: int, init: int)
{
	(k, idx) := resolve(c, name);
	if(keep != 0)
		emitop(c, "dup");
	case k {
	0 =>
		if(c.evaldyn != 0){
			tp0 := newtemp(c);
			putloc(c, tp0);
			emitopatom(c, "get_var", atomid(rc, "__dynset"));
			pushstr(c, dispname(c, name));
			getloc(c, tp0);
			emitop(c, "call2");
			if(keep == 0)
				emitop(c, "drop");
		}else if(c.strict != 0)
			emitopatom(c, "put_var_strict", atomid(rc, name));
		else
			emitopatom(c, "put_var", atomid(rc, name));
	1 =>
		if(idx < 4)
			emitop(c, "put_arg" + sys->sprint("%d", idx));
		else{
			emitop(c, "put_arg");
			emit16(c, idx);
		}
	2 =>
		li := idx + c.nparam;
		if(init == 0 && islex(c, c.vars[idx])){
			emitop(c, "put_loc_check");
			emit16(c, li);
		}else if(li < 4)
			emitop(c, "put_loc" + sys->sprint("%d", li));
		else{
			emitop(c, "put_loc");
			emit16(c, li);
		}
	3 =>
		if(c.evaldyn != 0){
			tp3 := newtemp(c);
			putloc(c, tp3);
			emitopatom(c, "get_var", atomid(rc, "__dynset"));
			pushstr(c, dispname(c, name));
			getloc(c, tp3);
			emitop(c, "call2");
			if(keep == 0)
				emitop(c, "drop");
		}else if(init != 0){
			emitop(c, "put_var_ref_check_init");
			emit16(c, idx);
		}else{
			emitop(c, "put_var_ref_check");
			emit16(c, idx);
		}
	4 =>
		putloc(c, c.t0);
		emitopatom(c, "get_var", atomid(rc, "__dynset"));
		pushstr(c, name);
		getloc(c, c.t0);
		emitop(c, "call2");
		emitop(c, "drop");
	}
}

putloc(c: ref CC, idx: int)
{
	li := idx + c.nparam;
	if(li < 4)
		emitop(c, "put_loc" + sys->sprint("%d", li));
	else{
		emitop(c, "put_loc");
		emit16(c, li);
	}
}

getloc(c: ref CC, idx: int)
{
	li := idx + c.nparam;
	if(li < 4)
		emitop(c, "get_loc" + sys->sprint("%d", li));
	else{
		emitop(c, "get_loc");
		emit16(c, li);
	}
}

pushstr(c: ref CC, x: string)
{
	v: JsRead->V;
	v.tag = JsRead->VSTR;
	v.s = x;
	cp := addcp(c, v);
	emitop(c, "push_const");
	emit32(c, cp);
}

locslot(c: ref CC, name: string): int
{
	(k, idx) := resolve(c, name);
	if(k == 2)
		return idx + c.nparam;
	return idx;
}

pushconstv(c: ref CC, v: JsRead->V)
{
	cp := addcp(c, v);
	emitop(c, "push_const");
	emit32(c, cp);
}

loadThisChecked(c: ref CC)
{
	if(c.thislocal >= 0){
		emitop(c, "get_loc_checkthis");
		emit16(c, c.thislocal);
	}else
		loadName(c, "this");
}

emitHome(c: ref CC)
{
	(k, idx) := resolve(c, " <home>");
	if(k == 1 || k == 2 || k == 3){
		loadName(c, " <home>");
		return;
	}
	if(has_evalhome != 0){
		pushconstv(c, evalhomev);
		return;
	}
	if(c.direct != 0){
		emitopatom(c, "get_var", atomid(rc, "__dynget"));
		pushstr(c, " <home>");
		emitop(c, "call1");
		return;
	}
	c.err = "SyntaxError: super property not allowed";
}

emitSuperCtor(c: ref CC)
{
	if(c.isarrow != 0){
		(kf, idxf) := resolve(c, " <superfunc>");
		if(kf == 1 || kf == 2 || kf == 3){
			loadName(c, " <superfunc>");
			emitop(c, "get_super");
			return;
		}
	}
	if(c.direct == 0 && (evallow & EV_SUPERCALL) != 0){
		emitop(c, "special_object");
		emitb(c, 2);
		emitop(c, "get_super");
		return;
	}
	if(c.direct != 0){
		emitopatom(c, "get_var", atomid(rc, "__dynget"));
		pushstr(c, " <superfunc>");
		emitop(c, "call1");
		emitop(c, "get_super");
		return;
	}
	(k, idx) := resolve(c, " <super>");
	if(k == 1 || k == 2 || k == 3){
		loadName(c, " <super>");
		return;
	}
	if(has_evalsuper != 0){
		pushconstv(c, evalsuperv);
		return;
	}
	if(has_evalactive != 0){
		loadName(c, "this.active_func");
		emitop(c, "get_super");
		return;
	}
	c.err = "SyntaxError: super call not allowed";
}

hasspread(n: ref Node): int
{
	for(i := 0; i < n.n; i++)
		if(n.kids[i] != nil && n.kids[i].k == NK_SPREAD)
			return 1;
	return 0;
}

genArgsArray(c: ref CC, n: ref Node)
{
	emitop(c, "array_from");
	emit16(c, 0);
	emitop(c, "push_0");
	for(i := 0; i < n.n; i++){
		kid := n.kids[i];
		if(kid != nil && kid.k == NK_SPREAD){
			genExpr(c, kid.a);
			emitop(c, "append");
		}else{
			genExpr(c, kid);
			emitop(c, "define_array_el");
			emitop(c, "inc");
		}
	}
	emitop(c, "drop");
}

genCall(c: ref CC, n: ref Node)
{
	if(n.a != nil && n.a.k == NK_SUPER){
		if((evallow & EV_SUPERCALL) == 0){
			c.err = "SyntaxError: super call not allowed";
			return;
		}
		if(hasspread(n) != 0){
			emitopatom(c, "get_var",
				atomid(rc, "__ctorapply"));
			emitSuperCtor(c);
			if(c.isarrow != 0)
				loadName(c, " <newtarget>");
			else{
				emitop(c, "special_object");
				emitb(c, 3);
			}
			genArgsArray(c, n);
			emitop(c, "call");
			emit16(c, 3);
		}else{
			emitSuperCtor(c);
			if(c.isarrow != 0)
				loadName(c, " <newtarget>");
			else{
				emitop(c, "special_object");
				emitb(c, 3);
			}
			for(i := 0; i < n.n; i++)
				genExpr(c, n.kids[i]);
			emitop(c, "call_constructor");
			emit16(c, n.n);
		}
		sres := newtemp(c);
		putloc(c, sres);
		getloc(c, sres);
		(kv0, iv0) := resolve(c, "this");
		if(kv0 == 3){
			emitop(c, "put_var_ref_check_init");
			emit16(c, iv0);
		}else{
			emitop(c, "put_loc_check_init");
			emit16(c, locslot(c, "this"));
		}
		if(c.fieldsidx >= 0)
			emitFieldsInit(c);
		getloc(c, sres);
		return;
	}
	if(n.a != nil && n.a.k == NK_MEMBER && n.a.a.k == NK_SUPER){
		loadThisChecked(c);
		emitHome(c);
		emitop(c, "get_super");
		emitopatom(c, "push_atom_value", atomid(rc, n.a.s));
		emitop(c, "get_array_el");
		if(hasspread(n) != 0){
			emitop(c, "swap");
			genArgsArray(c, n);
			emitop(c, "apply");
			emit16(c, 0);
			return;
		}
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(n.a != nil && n.a.k == NK_INDEX && n.a.a.k == NK_SUPER){
		loadThisChecked(c);
		emitHome(c);
		emitop(c, "get_super");
		genExpr(c, n.a.b);
		emitop(c, "get_array_el");
		if(hasspread(n) != 0){
			emitop(c, "swap");
			genArgsArray(c, n);
			emitop(c, "apply");
			emit16(c, 0);
			return;
		}
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(n.a != nil && n.a.k == NK_PRIVMEMBER){
		pk := pkind(c, n.a.s);
		if(pk == 0 && evalprivhas(n.a.s) != 0){
			genExpr(c, n.a.a);
			putloc(c, c.t0);
			getloc(c, c.t0);
			emitopatom(c, "get_var",
				atomid(rc, "__privtarget"));
			getloc(c, c.t0);
			emitPrivBind(c, n.a.s);
			emitop(c, "call2");
			for(i := 0; i < n.n; i++)
				genExpr(c, n.kids[i]);
			emitop(c, "call_method");
			emit16(c, n.n);
			return;
		}
		genExpr(c, n.a.a);
		if((pk & 1) != 0){
			emitop(c, "dup");
			loadName(c, n.a.s);
			emitop(c, "get_private_field");
		}else if((pk & 2) != 0){
			loadName(c, n.a.s);
			emitop(c, "check_brand");
		}else if((pk & 4) != 0){
			emitop(c, "dup");
			loadName(c, n.a.s + " <g>");
			emitop(c, "check_brand");
			emitop(c, "call_method");
			emit16(c, 0);
		}else if((pk & 8) != 0){
			emitop(c, "dup");
			loadName(c, n.a.s + " <s>");
			emitop(c, "check_brand");
			emitop(c, "nip");
			emitop(c, "drop");
			emitop(c, "undefined");
		}else{
			c.err = "unsupported private call";
		}
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(n.a != nil && n.a.k == NK_INDEX){
		if(hasspread(n) != 0){
			genExpr(c, n.a.a);
			genExpr(c, n.a.b);
			emitop(c, "get_array_el2");
			emitop(c, "swap");
			genArgsArray(c, n);
			emitop(c, "apply");
			emit16(c, 0);
		}else{
			genExpr(c, n.a.a);
			genExpr(c, n.a.b);
			emitop(c, "get_array_el2");
			for(i := 0; i < n.n; i++)
				genExpr(c, n.kids[i]);
			emitop(c, "call_method");
			emit16(c, n.n);
		}
		return;
	}
	if(n.a != nil && n.a.k == NK_IDENT && n.a.s == "eval"){
		fve := newtemp(c);
		loadName(c, "eval");
		putloc(c, fve);
		emitopatom(c, "get_var", atomid(rc, "__iseval"));
		getloc(c, fve);
		emitop(c, "call1");
		jfe := emitjump(c, "if_false");
		if(hasspread(n) != 0){
			emitopatom(c, "get_var",
				atomid(rc, "__directeval"));
			emitop(c, "undefined");
			genArgsArray(c, n);
			emitop(c, "apply");
			emit16(c, 0);
		}else if(n.n == 0){
			emitop(c, "undefined");
			emitopatom(c, "get_var",
				atomid(rc, "__directeval"));
			emitop(c, "call_method");
			emit16(c, 0);
		}else{
			emitop(c, "undefined");
			emitopatom(c, "get_var",
				atomid(rc, "__directevala"));
			for(i := 0; i < n.n; i++)
				genExpr(c, n.kids[i]);
			na1 := c.nalias;
			for(ai := 0; ai < na1; ai++){
				pushstr(c, c.aliasFrom[ai]);
				pushstr(c, c.aliasTo[ai]);
			}
			emitop(c, "push_i32");
			emit32(c, na1);
			emitop(c, "call_method");
			emit16(c, n.n + 2 * na1 + 1);
		}
		jend := emitjump(c, "goto");
		patch(c, jfe);
		if(hasspread(n) != 0){
			getloc(c, fve);
			emitop(c, "undefined");
			genArgsArray(c, n);
			emitop(c, "apply");
			emit16(c, 0);
		}else{
			getloc(c, fve);
			for(i := 0; i < n.n; i++)
				genExpr(c, n.kids[i]);
			emitop(c, "call");
			emit16(c, n.n);
		}
		patch(c, jend);
		return;
	}
	if(n.a != nil && n.a.k == NK_IDENT &&
	   useWith(c, n.a.s)){
		wl := c.withs[c.nwith - 1];
		getloc(c, wl);
		emitop(c, "with_get_ref");
		emit32(c, atomid(rc, n.a.s));
		pos := c.ncode;
		emit32(c, 0);
		emitb(c, 1);
		emitop(c, "undefined");
		loadNameCore(c, n.a.s);
		patchto(c, pos, c.ncode);
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(n.a != nil && n.a.k == NK_MEMBER){
		if(hasspread(n) != 0){
			genExpr(c, n.a.a);
			emitopatom(c, "get_field2", atomid(rc, n.a.s));
			emitop(c, "swap");
			genArgsArray(c, n);
			emitop(c, "apply");
			emit16(c, 0);
			return;
		}
		genExpr(c, n.a.a);
		emitopatom(c, "get_field2", atomid(rc, n.a.s));
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(hasspread(n) != 0){
		genExpr(c, n.a);
		emitop(c, "undefined");
		genArgsArray(c, n);
		emitop(c, "apply");
		emit16(c, 0);
		return;
	}
	genExpr(c, n.a);
	for(i := 0; i < n.n; i++)
		genExpr(c, n.kids[i]);
	emitop(c, "call");
	emit16(c, n.n);
}

genNew(c: ref CC, n: ref Node)
{
	if(hasspread(n) != 0){
		genExpr(c, n.a);
		emitop(c, "dup");
		genArgsArray(c, n);
		emitop(c, "apply");
		emit16(c, 1);
		return;
	}
	genExpr(c, n.a);
	emitop(c, "dup");
	for(i := 0; i < n.n; i++)
		genExpr(c, n.kids[i]);
	emitop(c, "call_constructor");
	emit16(c, n.n);
}

genUnary(c: ref CC, n: ref Node)
{
	if(n.s == "typeof"){
		if(n.a != nil && n.a.k == NK_IDENT){
			if(useWith(c, n.a.s)){
				wl := c.withs[c.nwith - 1];
				getloc(c, wl);
				emitop(c, "with_get_var");
				emit32(c, atomid(rc, n.a.s));
				pos := c.ncode;
				emit32(c, 0);
				emitb(c, 1);
				(k, idx) := resolve(c, n.a.s);
				if(k == 4){
					emitopatom(c, "get_var",
						atomid(rc, "__dyntypeof"));
					pushstr(c, n.a.s);
					emitop(c, "call1");
				}else if(k == 0)
					emitopatom(c, "get_var_undef",
						atomid(rc, n.a.s));
				else
					loadNameCore(c, n.a.s);
				patchto(c, pos, c.ncode);
			}else{
				(k, idx) := resolve(c, n.a.s);
				if(k == 4){
					emitopatom(c, "get_var",
						atomid(rc, "__dyntypeof"));
					pushstr(c, n.a.s);
					emitop(c, "call1");
				}else if(k == 0)
					emitopatom(c, "get_var_undef",
						atomid(rc, n.a.s));
				else
					loadName(c, n.a.s);
			}
		}else
			genExpr(c, n.a);
		emitop(c, "typeof");
		return;
	}
	if(n.s == "delete"){
		if(n.a != nil && n.a.opt != 0 &&
		   (n.a.k == NK_MEMBER || n.a.k == NK_INDEX ||
		    n.a.k == NK_CALL)){
			oldjc := c.optj;
			oldnc := c.optjn;
			c.optj = nil;
			c.optjn = 0;
			oldst := optshifttrue;
			optshifttrue = 1;
			if(n.a.k == NK_CALL){
				genOptExpr(c, n.a);
				emitop(c, "drop");
				emitop(c, "push_true");
			}else if(n.a.k == NK_MEMBER){
				genOptExpr(c, n.a.a);
				if(n.a.ohere != 0)
					optCheckVal(c);
				emitopatom(c, "push_atom_value",
					atomid(rc, n.a.s));
				emitop(c, "delete");
			}else{
				genOptExpr(c, n.a.a);
				if(n.a.ohere != 0)
					optCheckVal(c);
				genExpr(c, n.a.b);
				emitop(c, "delete");
			}
			lend := c.ncode;
			for(oi := 0; oi < c.optjn; oi++)
				patchto(c, c.optj[oi], lend);
			optshifttrue = oldst;
			c.optj = oldjc;
			c.optjn = oldnc;
			return;
		}
		if(n.a != nil && n.a.k == NK_MEMBER){
			if(n.a.a != nil && n.a.a.k == NK_SUPER){
				loadThisChecked(c);
				emitop(c, "drop");
				emitop(c, "throw_error");
				emit32(c, atomid(rc, "super"));
				emitb(c, 5);
				return;
			}
			genExpr(c, n.a.a);
			emitopatom(c, "push_atom_value", atomid(rc, n.a.s));
			emitop(c, "delete");
			return;
		}
		if(n.a != nil && n.a.k == NK_INDEX){
			if(n.a.a != nil && n.a.a.k == NK_SUPER){
				loadThisChecked(c);
				emitop(c, "drop");
				genExpr(c, n.a.b);
				emitop(c, "drop");
				emitop(c, "throw_error");
				emit32(c, atomid(rc, "super"));
				emitb(c, 5);
				return;
			}
			genExpr(c, n.a.a);
			genExpr(c, n.a.b);
			emitop(c, "delete");
			return;
		}
		if(n.a != nil && n.a.k == NK_IDENT &&
		   useWith(c, n.a.s)){
			wl := c.withs[c.nwith - 1];
			getloc(c, wl);
			emitop(c, "with_delete_var");
			emit32(c, atomid(rc, n.a.s));
			pos := c.ncode;
			emit32(c, 0);
			emitb(c, 1);
			(k, idx) := resolve(c, n.a.s);
			if(k == 0 || k == 4)
				emitopatom(c, "delete_var",
					atomid(rc, n.a.s));
			else
				emitop(c, "push_false");
			patchto(c, pos, c.ncode);
			return;
		}
		if(n.a != nil && n.a.k == NK_IDENT){
			(kd, idxd) := resolve(c, n.a.s);
			if(kd == 0 || kd == 4)
				emitopatom(c, "delete_var",
					atomid(rc, n.a.s));
			else
				emitop(c, "push_false");
			return;
		}
		genExpr(c, n.a);
		emitop(c, "drop");
		emitop(c, "push_true");
		return;
	}
	if(n.s == "void"){
		genExpr(c, n.a);
		emitop(c, "drop");
		emitop(c, "undefined");
		return;
	}
	genExpr(c, n.a);
	if(n.s == "-") emitop(c, "neg");
	else if(n.s == "+") emitop(c, "plus");
	else if(n.s == "!") emitop(c, "lnot");
	else if(n.s == "~") emitop(c, "not");
	else c.err = "unsupported unary " + n.s;
}

genUpdate(c: ref CC, n: ref Node, prefix: int)
{
	t := n.a;
	if(t != nil && t.k == NK_CALL){
		genExpr(c, t);
		emitop(c, "drop");
		emitThrowRef(c, "invalid assignment target");
		return;
	}
	if(t != nil && t.k == NK_PRIVMEMBER){
		objpr := newtemp(c);
		genExpr(c, t.a);
		putloc(c, objpr);
		pkpr := pkind(c, t.s);
		bpr := newtemp(c);
		pushPrivBind(c, t.s, pkpr, 0);
		putloc(c, bpr);
		emitopatom(c, "get_var", atomid(rc, "__privget"));
		getloc(c, objpr);
		getloc(c, bpr);
		emitop(c, "call2");
		if(prefix != 0){
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			nvpr := newtemp(c);
			putloc(c, nvpr);
			bpr2 := newtemp(c);
			pushPrivBind(c, t.s, pkpr, 1);
			putloc(c, bpr2);
			emitopatom(c, "get_var", atomid(rc, "__privset"));
			getloc(c, objpr);
			getloc(c, bpr2);
			getloc(c, nvpr);
			emitop(c, "call3");
			emitop(c, "drop");
			getloc(c, nvpr);
		}else{
			ovpr := newtemp(c);
			putloc(c, ovpr);
			getloc(c, ovpr);
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			nvpr2 := newtemp(c);
			putloc(c, nvpr2);
			bpr3 := newtemp(c);
			pushPrivBind(c, t.s, pkpr, 1);
			putloc(c, bpr3);
			emitopatom(c, "get_var", atomid(rc, "__privset"));
			getloc(c, objpr);
			getloc(c, bpr3);
			getloc(c, nvpr2);
			emitop(c, "call3");
			emitop(c, "drop");
			getloc(c, ovpr);
		}
		return;
	}
	if(t != nil && t.k == NK_IDENT){
		if(useWith(c, t.s)){
			btmpu := newtemp(c);
			ktmpu := newtemp(c);
			emitWithRef(c, t.s);
			putloc(c, ktmpu);
			putloc(c, btmpu);
			getloc(c, btmpu);
			getloc(c, ktmpu);
			emitop(c, "get_ref_value");
			oldu := newtemp(c);
			putloc(c, oldu);
			emitop(c, "drop");
			emitop(c, "drop");
			newu := newtemp(c);
			getloc(c, oldu);
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, newu);
			getloc(c, btmpu);
			getloc(c, ktmpu);
			getloc(c, newu);
			emitop(c, "put_ref_value");
			if(prefix != 0)
				getloc(c, newu);
			else
				getloc(c, oldu);
			return;
		}
		loadName(c, t.s);
		if(prefix != 0){
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			if(lookupconst(c, t.s) != 0){
				emitopatom(c, "throw_error", atomid(rc, t.s));
				emitb(c, 0);
				return;
			}
			storeName(c, t.s, 1);
		}else{
			if(n.s == "++") emitop(c, "post_inc");
			else emitop(c, "post_dec");
			# stack: old new
			if(lookupconst(c, t.s) != 0){
				emitopatom(c, "throw_error", atomid(rc, t.s));
				emitb(c, 0);
				return;
			}
			storeName(c, t.s, 0);	# stores new, pops it
		}
		return;
	}
	if(t != nil && t.k == NK_MEMBER && t.a.k == NK_SUPER){
		loadThisChecked(c);
		emitHome(c);
		emitop(c, "get_super");
		emitopatom(c, "push_atom_value", atomid(rc, t.s));
		emitop(c, "get_super_value");
		if(prefix != 0){
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, c.t1);
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			emitopatom(c, "push_atom_value", atomid(rc, t.s));
			getloc(c, c.t1);
			emitop(c, "put_super_value");
			getloc(c, c.t1);
		}else{
			otmp := newtemp(c);
			putloc(c, otmp);
			getloc(c, otmp);
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, c.t1);
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			emitopatom(c, "push_atom_value", atomid(rc, t.s));
			getloc(c, c.t1);
			emitop(c, "put_super_value");
			getloc(c, otmp);
		}
		return;
	}
	if(t != nil && t.k == NK_INDEX && t.a.k == NK_SUPER){
		loadThisChecked(c);
		emitHome(c);
		emitop(c, "get_super");
		putloc(c, c.t0);
		genExpr(c, t.b);
		emitop(c, "to_propkey");
		putloc(c, c.t1);
		loadName(c, "this");
		getloc(c, c.t0);
		getloc(c, c.t1);
		emitop(c, "get_super_value");
		if(prefix != 0){
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, c.t2);
			loadName(c, "this");
			getloc(c, c.t0);
			getloc(c, c.t1);
			getloc(c, c.t2);
			emitop(c, "put_super_value");
			getloc(c, c.t2);
		}else{
			otmp2 := newtemp(c);
			putloc(c, otmp2);
			getloc(c, otmp2);
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, c.t2);
			loadName(c, "this");
			getloc(c, c.t0);
			getloc(c, c.t1);
			getloc(c, c.t2);
			emitop(c, "put_super_value");
			getloc(c, otmp2);
		}
		return;
	}
	if(t != nil && t.k == NK_MEMBER){
		objmu := newtemp(c);
		genExpr(c, t.a);
		putloc(c, objmu);
		getloc(c, objmu);
		emitopatom(c, "get_field", atomid(rc, t.s));
		newmu := newtemp(c);
		if(prefix != 0){
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, newmu);
			getloc(c, objmu);
			getloc(c, newmu);
			emitPutField(c, t.s);
			getloc(c, newmu);
		}else{
			if(n.s == "++") emitop(c, "post_inc");
			else emitop(c, "post_dec");
			putloc(c, newmu);
			getloc(c, objmu);
			getloc(c, newmu);
			emitPutField(c, t.s);
		}
		return;
	}
	if(t != nil && t.k == NK_INDEX){
		objiu := newtemp(c);
		genExpr(c, t.a);
		putloc(c, objiu);
		keyiu := newtemp(c);
		genExpr(c, t.b);
		putloc(c, keyiu);
		getloc(c, objiu);
		emitop(c, "to_object");
		emitop(c, "drop");
		getloc(c, keyiu);
		emitop(c, "to_propkey");
		putloc(c, keyiu);
		getloc(c, objiu);
		getloc(c, keyiu);
		emitop(c, "get_array_el");
		newiu := newtemp(c);
		if(prefix != 0){
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, newiu);
			getloc(c, objiu);
			getloc(c, keyiu);
			getloc(c, newiu);
			emitop(c, "put_array_el");
			getloc(c, newiu);
		}else{
			if(n.s == "++") emitop(c, "post_inc");
			else emitop(c, "post_dec");
			putloc(c, newiu);
			getloc(c, objiu);
			getloc(c, keyiu);
			getloc(c, newiu);
			emitop(c, "put_array_el");
		}
		return;
	}
	c.err = "unsupported update target";
}

# destructure the value in local slot t into the bindings of pattern pat
dispname(c: ref CC, name: string): string
{
	for(j := c.nalias - 1; j >= 0; j--)
		if(c.aliasTo[j] == name)
			return c.aliasFrom[j];
	return name;
}

lookupconst(c: ref CC, name: string): int
{
	for(q := c; q != nil; q = q.parent){
		nm := name;
		for(j := q.nalias - 1; j >= 0; j--)
			if(q.aliasFrom[j] == nm){
				nm = q.aliasTo[j];
				break;
			}
		for(i := 0; i < q.nparam; i++)
			if(q.params[i] == nm)
				return 0;
		for(i = 0; i < q.nvar; i++)
			if(q.vars[i] == nm)
				return isconst(q, nm);
		if(q.ismodule != 0 && isconst(q, nm) != 0)
			return 1;
	}
	return 0;
}

immutableName(c: ref CC, name: string): int
{
	for(q := c; q != nil; q = q.parent){
		for(j := 0; j < q.nalias; j++)
			if(q.aliasFrom[j] == name)
				return 0;
		for(i := 0; i < q.nparam; i++)
			if(q.params[i] == name)
				return 0;
		if(q.fname == name)
			return 1;
		for(i = 0; i < q.nvar; i++)
			if(q.vars[i] == name)
				return 0;
	}
	return 0;
}

isAnonExpr(e: ref Node): int
{
	if(e == nil)
		return 0;
	if(e.k == NK_FUNC && e.s == "")
		return 1;
	if(e.k == NK_ARROW)
		return 1;
	if(e.k == NK_CLASS && e.s == "")
		return 1;
	return 0;
}

infername(c: ref CC, e: ref Node, name: string)
{
	if(e == nil || name == "")
		return;
	anon := 0;
	if(e.k == NK_FUNC && e.s == "")
		anon = 1;
	else if(e.k == NK_ARROW)
		anon = 1;
	else if(e.k == NK_CLASS && e.s == "")
		anon = 1;
	if(anon != 0)
		emitopatom(c, "set_name",
			atomid(rc, dispname(c, name)));
}

closeLocalName(c: ref CC, name: string)
{
	(k, idx) := resolve(c, name);
	if(k == 2){
		emitop(c, "close_loc");
		emit16(c, idx + c.nparam);
	}
}

# close lexical loop-head cells so closures created in one iteration keep
# their binding while the next iteration gets a fresh one
closeLexHead(c: ref CC, head: ref Node)
{
	if(head == nil || head.k != NK_VAR || head.s == "var")
		return;
	for(i := 0; i < head.n; i++){
		d := head.kids[i];
		if(d == nil)
			continue;
		if(d.a != nil && (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT)){
			names := patAllNames(nil, d.a);
			for(j := 0; j < len names; j++)
				closeLocalName(c, names[j]);
		}else if(d.s != "")
			closeLocalName(c, d.s);
	}
}

RefTmp: adt {
	kind:	int;	# 0 ident/pattern, 1 .name, 2 [key]
	base:	int;
	key:	int;
};

evalAssignRef(c: ref CC, t: ref Node): RefTmp
{
	r: RefTmp;
	r.kind = 0;
	r.base = -1;
	r.key = -1;
	if(t == nil)
		return r;
	if(t.k == NK_MEMBER && t.a != nil && t.a.k != NK_SUPER){
		genExpr(c, t.a);
		r.base = newtemp(c);
		putloc(c, r.base);
		r.kind = 1;
	}else if(t.k == NK_INDEX && t.a != nil &&
	   t.a.k != NK_SUPER){
		genExpr(c, t.a);
		r.base = newtemp(c);
		putloc(c, r.base);
		genExpr(c, t.b);
		r.key = newtemp(c);
		putloc(c, r.key);
		r.kind = 2;
	}else if(t.k == NK_INDEX && t.a != nil &&
	   t.a.k == NK_SUPER){
		genExpr(c, t.b);
		emitop(c, "to_propkey");
		r.key = newtemp(c);
		putloc(c, r.key);
		r.kind = 4;
	}else if(t.k == NK_PRIVMEMBER && t.a != nil){
		genExpr(c, t.a);
		r.base = newtemp(c);
		putloc(c, r.base);
		r.kind = 3;
	}
	return r;
}

putAssignTarget(c: ref CC, t: ref Node, r: RefTmp, vt: int)
{
	if(t == nil)
		return;
	if(t.k == NK_IDENT){
		getloc(c, vt);
		infername(c, nil, "");
		storeName(c, t.s, 0);
		return;
	}
	if(t.k == NK_MEMBER){
		if(t.a != nil && t.a.k == NK_SUPER){
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			emitopatom(c, "push_atom_value",
				atomid(rc, t.s));
			getloc(c, vt);
			emitop(c, "put_super_value");
			return;
		}
		if(r.kind == 1)
			getloc(c, r.base);
		else if(t.a != nil)
			genExpr(c, t.a);
		getloc(c, vt);
		emitPutField(c, t.s);
		return;
	}
	if(t.k == NK_INDEX){
		if(t.a != nil && t.a.k == NK_SUPER){
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			if(r.key >= 0)
				getloc(c, r.key);
			else{
				genExpr(c, t.b);
				emitop(c, "to_propkey");
			}
			getloc(c, vt);
			emitop(c, "put_super_value");
			return;
		}
		if(r.kind == 2){
			getloc(c, r.base);
			getloc(c, r.key);
			emitop(c, "to_propkey");
		}else{
			genExpr(c, t.a);
			genExpr(c, t.b);
			emitop(c, "to_propkey");
		}
		getloc(c, vt);
		emitop(c, "put_array_el");
		return;
	}
	if(t.k == NK_PRIVMEMBER){
		pk := pkind(c, t.s);
		bsetp := newtemp(c);
		pushPrivBind(c, t.s, pk, 1);
		putloc(c, bsetp);
		emitopatom(c, "get_var", atomid(rc, "__privset"));
		getloc(c, r.base);
		getloc(c, bsetp);
		getloc(c, vt);
		emitop(c, "call3");
		emitop(c, "drop");
		return;
	}
	if(t.k == NK_ARRAY || t.k == NK_OBJECT)
		genBind(c, t, vt);
}

genAssignArray(c: ref CC, pat: ref Node, t: int)
{
	getloc(c, t);
	emitop(c, "for_of_start");
	c.geniters++;
	for(i := 0; i < pat.n; i++){
		kid := pat.kids[i];
		if(kid == nil){
			emitop(c, "for_of_next");
			emitb(c, 0);
			emitop(c, "drop");
			emitop(c, "drop");
			continue;
		}
		if(kid.k == NK_REST){
			target := kid.a;
			rr := evalAssignRef(c, target);
			arrl := newtemp(c);
			emitop(c, "array_from");
			emit16(c, 0);
			putloc(c, arrl);
			posl := newtemp(c);
			emitop(c, "push_0");
			putloc(c, posl);
			vtr := newtemp(c);
			ltop := c.ncode;
			emitop(c, "for_of_next");
			emitb(c, 0);
			donej := emitjump(c, "if_true");
			putloc(c, vtr);
			getloc(c, arrl);
			getloc(c, posl);
			getloc(c, vtr);
			emitop(c, "array_from");
			emit16(c, 1);
			emitop(c, "append");
			putloc(c, posl);
			emitop(c, "drop");
			emitjumpback(c, "goto", ltop);
			patch(c, donej);
			emitop(c, "drop");
			if(c.geniters > 0)
				c.geniters--;
			emitop(c, "iterator_close");
			if(target != nil &&
			   (target.k == NK_ARRAY || target.k == NK_OBJECT))
				genBind(c, target, arrl);
			else
				putAssignTarget(c, target, rr, arrl);
			return;
		}
		target := kid;
		if(kid.k == NK_ASSIGN)
			target = kid.a;
		rr2 := evalAssignRef(c, target);
		emitop(c, "for_of_next");
		emitb(c, 0);
		emitop(c, "drop");
		vt := newtemp(c);
		putloc(c, vt);
		if(kid.k == NK_ASSIGN){
			getloc(c, vt);
			emitop(c, "undefined");
			emitop(c, "strict_eq");
			jf := emitjump(c, "if_false");
			if(target != nil && target.k == NK_IDENT &&
			   target.paren == 0 && kid.b != nil &&
			   kid.b.k == NK_CLASS && kid.b.s == "")
				pendingclassname = dispname(c, target.s);
			genExpr(c, kid.b);
			if(target != nil && target.k == NK_IDENT &&
			   target.paren == 0)
				infername(c, kid.b,
					dispname(c, target.s));
			putloc(c, vt);
			patch(c, jf);
		}
		if(target != nil &&
		   (target.k == NK_ARRAY || target.k == NK_OBJECT))
			genBind(c, target, vt);
		else
			putAssignTarget(c, target, rr2, vt);
	}
	if(c.geniters > 0)
		c.geniters--;
	emitop(c, "iterator_close");
}

genBindArray(c: ref CC, pat: ref Node, t: int)
{
	if(pat.asg != 0){
		genAssignArray(c, pat, t);
		return;
	}
	getloc(c, t);
	emitop(c, "for_of_start");
	c.geniters++;
	for(i := 0; i < pat.n; i++){
		kid := pat.kids[i];
		if(kid == nil){
			emitop(c, "for_of_next");
			emitb(c, 0);
			emitop(c, "drop");
			emitop(c, "drop");
			continue;
		}
		if(kid.k == NK_REST){
			arrl := newtemp(c);
			emitop(c, "array_from");
			emit16(c, 0);
			putloc(c, arrl);
			posl := newtemp(c);
			emitop(c, "push_0");
			putloc(c, posl);
			vtr := newtemp(c);
			ltop := c.ncode;
			emitop(c, "for_of_next");
			emitb(c, 0);
			donej := emitjump(c, "if_true");
			putloc(c, vtr);
			getloc(c, arrl);
			getloc(c, posl);
			getloc(c, vtr);
			emitop(c, "array_from");
			emit16(c, 1);
			emitop(c, "append");
			putloc(c, posl);
			emitop(c, "drop");
			emitjumpback(c, "goto", ltop);
			patch(c, donej);
			emitop(c, "drop");
			if(c.geniters > 0)
				c.geniters--;
			emitop(c, "iterator_close");
			genBind(c, kid.a, arrl);
			return;
		}
		emitop(c, "for_of_next");
		emitb(c, 0);
		emitop(c, "drop");
		vtn := newtemp(c);
		putloc(c, vtn);
		genBind(c, kid, vtn);
	}
	if(c.geniters > 0)
		c.geniters--;
	emitop(c, "iterator_close");
}

genAssignObject(c: ref CC, pat: ref Node, t: int)
{
	srcl := newtemp(c);
	getloc(c, t);
	emitop(c, "to_object");
	putloc(c, srcl);
	keylocs: array of int = nil;
	keystr: array of string = nil;
	if(pat.n > 0){
		keylocs = array[pat.n] of int;
		keystr = array[pat.n] of string;
	}
	nkeys := 0;
	restkid: ref Node = nil;
	for(i := 0; i < pat.n; i++){
		p := pat.kids[i];
		if(p == nil)
			continue;
		if(p.s == "..."){
			restkid = p;
			break;
		}
		target := p.a;
		if(target != nil && target.k == NK_ASSIGN)
			target = target.a;
		kt := -1;
		ks := "";
		if((p.iv & OF_COMPUTED) != 0){
			genExpr(c, p.c);
			emitop(c, "to_propkey");
			kt = newtemp(c);
			putloc(c, kt);
		}else
			ks = p.s;
		rr := evalAssignRef(c, target);
		vtmp := newtemp(c);
		if(kt >= 0){
			getloc(c, srcl);
			getloc(c, kt);
			emitop(c, "get_array_el");
		}else{
			getloc(c, srcl);
			emitopatom(c, "get_field", atomid(rc, ks));
		}
		putloc(c, vtmp);
		if(p.a != nil && p.a.k == NK_ASSIGN){
			getloc(c, vtmp);
			emitop(c, "undefined");
			emitop(c, "strict_eq");
			jf := emitjump(c, "if_false");
			if(target != nil && target.k == NK_IDENT &&
			   target.paren == 0 && p.a.b != nil &&
			   p.a.b.k == NK_CLASS && p.a.b.s == "")
				pendingclassname = dispname(c, target.s);
			genExpr(c, p.a.b);
			if(target != nil && target.k == NK_IDENT &&
			   target.paren == 0)
				infername(c, p.a.b,
					dispname(c, target.s));
			putloc(c, vtmp);
			patch(c, jf);
		}
		if(target != nil && (target.k == NK_ARRAY ||
		   target.k == NK_OBJECT))
			genBind(c, target, vtmp);
		else
			putAssignTarget(c, target, rr, vtmp);
		keylocs[nkeys] = kt;
		keystr[nkeys] = ks;
		nkeys++;
	}
	if(restkid != nil){
		target2 := restkid.a;
		rr2 := evalAssignRef(c, target2);
		rt := newtemp(c);
		emitop(c, "object");
		putloc(c, rt);
		getloc(c, rt);
		getloc(c, srcl);
		for(k := 0; k < nkeys; k++)
			if(keylocs[k] >= 0)
				getloc(c, keylocs[k]);
			else
				pushstr(c, keystr[k]);
		emitop(c, "array_from");
		emit16(c, nkeys);
		emitop(c, "copy_data_properties");
		emitb(c, 6);
		emitop(c, "drop");
		emitop(c, "drop");
		emitop(c, "drop");
		if(target2 != nil && (target2.k == NK_ARRAY ||
		   target2.k == NK_OBJECT))
			genBind(c, target2, rt);
		else
			putAssignTarget(c, target2, rr2, rt);
	}
}

genBindObject(c: ref CC, pat: ref Node, t: int)
{
	srcl := newtemp(c);
	getloc(c, t);
	emitop(c, "to_object");
	putloc(c, srcl);
	keylocs: array of int = nil;
	keystr: array of string = nil;
	if(pat.n > 0){
		keylocs = array[pat.n] of int;
		keystr = array[pat.n] of string;
	}
	nkeys := 0;
	restkid: ref Node = nil;
	for(i := 0; i < pat.n; i++){
		p := pat.kids[i];
		if(p == nil)
			continue;
		if(p.s == "..."){
			restkid = p;
			break;
		}
		kt := -1;
		if((p.iv & OF_COMPUTED) != 0){
			genExpr(c, p.c);
			emitop(c, "to_propkey");
			kt = newtemp(c);
			putloc(c, kt);
		}
		tgt: ref Node;
		defn: ref Node = nil;
		tgt = p.a;
		if(tgt != nil && tgt.k == NK_ASSIGN &&
		   tgt.a != nil && tgt.a.k == NK_IDENT &&
		   tgt.a.paren == 0){
			defn = tgt;
			tgt = tgt.a;
		}
		wb := -1;
		wk := -1;
		if(tgt != nil && tgt.k == NK_IDENT &&
		   tgt.paren == 0 && tgt.s != "" &&
		   useWith(c, tgt.s)){
			emitWithRef(c, tgt.s);
			wk = newtemp(c);
			putloc(c, wk);
			wb = newtemp(c);
			putloc(c, wb);
		}
		if((p.iv & OF_COMPUTED) != 0){
			getloc(c, srcl);
			getloc(c, kt);
			emitop(c, "get_array_el");
			keylocs[nkeys] = kt;
			keystr[nkeys] = "";
		}else{
			getloc(c, srcl);
			emitopatom(c, "get_field", atomid(rc, p.s));
			keylocs[nkeys] = -1;
			keystr[nkeys] = p.s;
		}
		vtmp := newtemp(c);
		putloc(c, vtmp);
		if(wb >= 0){
			if(defn != nil){
				getloc(c, vtmp);
				emitop(c, "undefined");
				emitop(c, "strict_eq");
				jfd := emitjump(c, "if_false");
				if(defn.b != nil && defn.b.k == NK_CLASS &&
				   defn.b.s == "")
					pendingclassname =
						dispname(c, tgt.s);
				genExpr(c, defn.b);
				infername(c, defn.b,
					dispname(c, tgt.s));
				putloc(c, vtmp);
				patch(c, jfd);
			}
			getloc(c, wb);
			getloc(c, wk);
			getloc(c, vtmp);
			emitop(c, "put_ref_value");
		}else
			genBind(c, p.a, vtmp);
		nkeys++;
	}
	if(restkid != nil){
		rt := newtemp(c);
		emitop(c, "object");
		putloc(c, rt);
		getloc(c, rt);
		getloc(c, srcl);
		for(k := 0; k < nkeys; k++)
			if(keylocs[k] >= 0)
				getloc(c, keylocs[k]);
			else
				pushstr(c, keystr[k]);
		emitop(c, "array_from");
		emit16(c, nkeys);
		emitop(c, "copy_data_properties");
		emitb(c, 6);
		emitop(c, "drop");
		emitop(c, "drop");
		emitop(c, "drop");
		genBind(c, restkid.a, rt);
	}
}

genBind(c: ref CC, pat: ref Node, t: int)
{
	if(pat == nil)
		return;
	case pat.k {
	NK_IDENT =>
		if(c.bindglx != 0){
			emitopatom(c, "get_var",
				atomid(rc, "__glxset"));
			pushstr(c, pat.s);
			getloc(c, t);
			emitop(c, "call2");
			emitop(c, "drop");
		}else{
			getloc(c, t);
			storeNameInit(c, pat.s, 0);
		}
	NK_ASSIGN =>
		getloc(c, t);
		emitop(c, "undefined");
		emitop(c, "strict_eq");
		jf := emitjump(c, "if_false");
		if(pat.a != nil && pat.a.k == NK_IDENT &&
		   pat.a.paren == 0 && pat.b != nil &&
		   pat.b.k == NK_CLASS && pat.b.s == "")
			pendingclassname = dispname(c, pat.a.s);
		genExpr(c, pat.b);
		if(pat.a != nil && pat.a.k == NK_IDENT &&
		   pat.a.paren == 0)
			infername(c, pat.b, dispname(c, pat.a.s));
		putloc(c, t);
		patch(c, jf);
		genBind(c, pat.a, t);
	NK_REST =>
		genBind(c, pat.a, t);
	NK_MEMBER =>
		if(pat.a.k == NK_SUPER){
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			emitopatom(c, "push_atom_value",
				atomid(rc, pat.s));
			getloc(c, t);
			emitop(c, "put_super_value");
		}else{
			genExpr(c, pat.a);
			getloc(c, t);
			emitPutField(c, pat.s);
		}
	NK_INDEX =>
		if(pat.a.k == NK_SUPER){
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			genExpr(c, pat.b);
			emitop(c, "to_propkey");
			getloc(c, t);
			emitop(c, "put_super_value");
		}else{
			genExpr(c, pat.a);
			genExpr(c, pat.b);
			getloc(c, t);
			emitop(c, "put_array_el");
		}
	NK_ARRAY =>
		genBindArray(c, pat, t);
	NK_OBJECT =>
		if(pat.asg != 0)
			genAssignObject(c, pat, t);
		else
			genBindObject(c, pat, t);
	}
}

# for direct eval, var declarations of destructured names must also reach
# the caller's variable environment
emitPatDyn(c: ref CC, pat: ref Node){
	if(pat == nil || c.direct == 0)
		return;
	case pat.k {
	NK_IDENT =>
		if(pat.s != "")
			emitdynset(c, pat.s);
	NK_ARRAY =>
		for(i := 0; i < pat.n; i++)
			if(pat.kids[i] != nil)
				emitPatDyn(c, pat.kids[i]);
	NK_OBJECT =>
		for(i := 0; i < pat.n; i++)
			if(pat.kids[i] != nil)
				emitPatDyn(c, pat.kids[i].a);
	NK_PROP =>
		emitPatDyn(c, pat.a);
	NK_ASSIGN or NK_REST =>
		emitPatDyn(c, pat.a);
	}
}

# track block-scoped function declaration renames while generating a block
pushBlockAliases(c: ref CC, n: ref Node)
{
	for(i := 0; i < n.n; i++){
		k := n.kids[i];
		if(k == nil || k.k != NK_FUNCDECL || k.d == nil)
			continue;
		pushAlias(c, k.d.s, k.s);
	}
}

popBlockAliases(c: ref CC, n: ref Node)
{
	for(i := 0; i < n.n; i++){
		k := n.kids[i];
		if(k == nil || k.k != NK_FUNCDECL || k.d == nil)
			continue;
		if(c.nalias > 0)
			c.nalias--;
	}
}

pushAlias(c: ref CC, fromName: string, toName: string)
{
	if(c.nalias >= c.aliasCap){
		nc := c.aliasCap * 2;
		if(nc < 8)
			nc = 8;
		na := array[nc] of string;
		nb := array[nc] of string;
		for(j := 0; j < c.nalias; j++){
			na[j] = c.aliasFrom[j];
			nb[j] = c.aliasTo[j];
		}
		c.aliasFrom = na;
		c.aliasTo = nb;
		c.aliasCap = nc;
	}
	c.aliasFrom[c.nalias] = fromName;
	c.aliasTo[c.nalias] = toName;
	c.nalias++;
}

popAlias(c: ref CC)
{
	if(c.nalias > 0)
		c.nalias--;
}

# plain append (duplicates matter: the arrays are parallel to catch bindings)
appendStr(a: array of string, x: string): array of string
{
	na := array[len a + 1] of string;
	for(i := 0; i < len a; i++)
		na[i] = a[i];
	na[len a] = x;
	return na;
}

# rename the bindings of a catch parameter pattern to hidden locals and
# record the original names so references inside the block can alias them
renameCatchPat(pat: ref Node, id: int)
{
	if(pat == nil)
		return;
	case pat.k {
	NK_IDENT =>
		orig := pat.s;
		pat.s = "$cp" + sys->sprint("%d", ncatch);
		ncatch++;
		catchOrig = appendStr(catchOrig, orig);
		catchHidden = appendStr(catchHidden, pat.s);
		catchN[id] = catchN[id] + 1;
	NK_ARRAY =>
		for(i := 0; i < pat.n; i++)
			renameCatchPat(pat.kids[i], id);
	NK_OBJECT =>
		for(i := 0; i < pat.n; i++)
			if(pat.kids[i] != nil)
				renameCatchPat(pat.kids[i].a, id);
	NK_ASSIGN or NK_REST or NK_PROP =>
		renameCatchPat(pat.a, id);
	}
}

# push aliases for the catch pattern bindings of catch node id
pushCatchAliases(c: ref CC, id: int)
{
	if(id < 0 || id >= len catchStart)
		return;
	for(k := 0; k < catchN[id]; k++)
		pushAlias(c, catchOrig[catchStart[id] + k],
			catchHidden[catchStart[id] + k]);
}

popCatchAliases(c: ref CC, id: int)
{
	if(id < 0 || id >= len catchStart)
		return;
	for(k := 0; k < catchN[id]; k++)
		popAlias(c);
}

# generate a function body or eval program: direct function declarations are
# hoisted (instantiated) before any other statement
genBody(c: ref CC, body: ref Node)
{
	if(body == nil)
		return;
	if(body.k == NK_PROGRAM || body.k == NK_BLOCK){
		(hu, hw) := usingScan(body);
		uc: UsingCtx;
		if(hu != 0)
			uc = usingBegin(c, hw);
		oldhf := c.hoistfn;
		c.hoistfn = 1;
		for(i := 0; i < body.n; i++){
			k := body.kids[i];
			if(k != nil && k.k == NK_FUNCDECL)
				gen(c, k);
		}
		c.hoistfn = oldhf;
		for(i = 0; i < body.n; i++){
			k := body.kids[i];
			if(k == nil)
				continue;
			if(k.k == NK_FUNCDECL){
				if(k.iv == 1)
					emitAnnexCopy(c, k);
				continue;
			}
			gen(c, k);
		}
		if(hu != 0)
			usingEnd(c, uc);
		return;
	}
	gen(c, body);
}

# ---------------- block-scoped lexical declarations ----------------

# rename the bindings of a block's lexical declarations to hidden locals
renameBlkPat(pat: ref Node, id: int)
{
	if(pat == nil)
		return;
	case pat.k {
	NK_IDENT =>
		orig := pat.s;
		pat.s = "$bl" + sys->sprint("%d", ncatch);
		ncatch++;
		blkOrig = appendStr(blkOrig, orig);
		blkHidden = appendStr(blkHidden, pat.s);
		blkN[id] = blkN[id] + 1;
	NK_ARRAY =>
		for(i := 0; i < pat.n; i++)
			renameBlkPat(pat.kids[i], id);
	NK_OBJECT =>
		for(i := 0; i < pat.n; i++)
			if(pat.kids[i] != nil)
				renameBlkPat(pat.kids[i].a, id);
	NK_ASSIGN or NK_REST or NK_PROP =>
		renameBlkPat(pat.a, id);
	}
}

renameLexStmt(k: ref Node, id: int)
{
	if(k == nil)
		return;
	if(k.k == NK_VAR && k.s != "var"){
		for(b2 := 0; b2 < k.n; b2++){
			if(k.kids[b2] == nil)
				continue;
			if(k.kids[b2].a != nil &&
			   (k.kids[b2].a.k == NK_ARRAY ||
			    k.kids[b2].a.k == NK_OBJECT))
				renameBlkPat(k.kids[b2].a, id);
			else if(k.kids[b2].s != ""){
				orig := k.kids[b2].s;
				k.kids[b2].s = "$bl" +
					sys->sprint("%d", ncatch);
				ncatch++;
				blkOrig = appendStr(blkOrig, orig);
				blkHidden = appendStr(blkHidden,
					k.kids[b2].s);
				blkN[id] = blkN[id] + 1;
			}
		}
	}else if(k.k == NK_CLASSDECL){
		orig := k.s;
		k.s = "$bl" + sys->sprint("%d", ncatch);
		ncatch++;
		blkOrig = appendStr(blkOrig, orig);
		blkHidden = appendStr(blkHidden, k.s);
		blkN[id] = blkN[id] + 1;
	}else if(k.k == NK_FUNCDECL && k.d == nil && k.iv == 0){
		orig := k.s;
		k.s = "$bf" + sys->sprint("%d", nbfn);
		nbfn++;
		k.d = mkid(orig);
		blkOrig = appendStr(blkOrig, orig);
		blkHidden = appendStr(blkHidden, k.s);
		blkN[id] = blkN[id] + 1;
	}else if(k.k == NK_FUNCDECL && k.d != nil){
		blkOrig = appendStr(blkOrig, k.d.s);
		blkHidden = appendStr(blkHidden, k.s);
		blkN[id] = blkN[id] + 1;
	}
}

blockRename(n: ref Node)
{
	if(n == nil)
		return;
	case n.k {
	NK_BLOCK =>
		if(n.fb != 0){
			for(i := 0; i < n.n; i++)
				blockRename(n.kids[i]);
			return;
		}
		id := len blkStart;
		nk := array[id + 1] of int;
		for(i := 0; i < id; i++)
			nk[i] = blkStart[i];
		nk[id] = len blkOrig;
		blkStart = nk;
		nn := array[id + 1] of int;
		for(i = 0; i < id; i++)
			nn[i] = blkN[i];
		nn[id] = 0;
		blkN = nn;
		for(b1 := 0; b1 < n.n; b1++){
			k := n.kids[b1];
			if(k == nil)
				continue;
			if(k.k == NK_VAR && k.s != "var"){
				for(b2 := 0; b2 < k.n; b2++){
					if(k.kids[b2] == nil)
						continue;
					if(k.kids[b2].a != nil &&
					   (k.kids[b2].a.k == NK_ARRAY ||
					    k.kids[b2].a.k == NK_OBJECT))
						renameBlkPat(k.kids[b2].a, id);
					else if(k.kids[b2].s != ""){
						orig := k.kids[b2].s;
						k.kids[b2].s = "$bl" +
							sys->sprint("%d", ncatch);
						ncatch++;
						blkOrig = appendStr(blkOrig,
							orig);
						blkHidden = appendStr(blkHidden,
							k.kids[b2].s);
						blkN[id] = blkN[id] + 1;
					}
				}
			}else if(k.k == NK_CLASSDECL){
				orig := k.s;
				k.s = "$bl" + sys->sprint("%d", ncatch);
				ncatch++;
				blkOrig = appendStr(blkOrig, orig);
				blkHidden = appendStr(blkHidden, k.s);
				blkN[id] = blkN[id] + 1;
			}else if(k.k == NK_FUNCDECL && k.d == nil && k.iv == 0){
				# a block-level function declaration is block scoped
				# (no Annex B copy when the code is strict)
				orig := k.s;
				k.s = "$bf" + sys->sprint("%d", nbfn);
				nbfn++;
				k.d = mkid(orig);
				blkOrig = appendStr(blkOrig, orig);
				blkHidden = appendStr(blkHidden, k.s);
				blkN[id] = blkN[id] + 1;
			}
		}
		n.iv = id + 1;
		for(i = 0; i < n.n; i++)
			blockRename(n.kids[i]);
	NK_IF or NK_WHILE or NK_DOWHILE or NK_WITH =>
		blockRename(n.a);
		blockRename(n.b);
		blockRename(n.c);
		blockRename(n.d);
	NK_LABEL =>
		blockRename(n.a);
		blockRename(n.b);
		blockRename(n.c);
		blockRename(n.d);
	NK_FOR or NK_FORIN =>
		if(n.a != nil && n.a.k == NK_VAR && n.a.s != "var"){
			# loop-head lexical declarations are scoped to the loop
			id2 := len blkStart;
			nk2 := array[id2 + 1] of int;
			for(i := 0; i < id2; i++)
				nk2[i] = blkStart[i];
			nk2[id2] = len blkOrig;
			blkStart = nk2;
			nn2 := array[id2 + 1] of int;
			for(i = 0; i < id2; i++)
				nn2[i] = blkN[i];
			nn2[id2] = 0;
			blkN = nn2;
			for(fi := 0; fi < n.a.n; fi++){
				d := n.a.kids[fi];
				if(d == nil)
					continue;
				if(d.a != nil &&
				   (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT))
					renameBlkPat(d.a, id2);
				else if(d.s != ""){
					orig := d.s;
					d.s = "$bl" + sys->sprint("%d", ncatch);
					ncatch++;
					blkOrig = appendStr(blkOrig, orig);
					blkHidden = appendStr(blkHidden, d.s);
					blkN[id2] = blkN[id2] + 1;
				}
			}
			n.iv = id2 + 1;
		}
		blockRename(n.a);
		blockRename(n.b);
		blockRename(n.c);
		blockRename(n.d);
	NK_TRY =>
		blockRename(n.a);
		blockRename(n.b);
		blockRename(n.c);
		blockRename(n.d);
	NK_SWITCH =>
		id3 := len blkStart;
		nk3 := array[id3 + 1] of int;
		for(i := 0; i < id3; i++)
			nk3[i] = blkStart[i];
		nk3[id3] = len blkOrig;
		blkStart = nk3;
		nn3 := array[id3 + 1] of int;
		for(i = 0; i < id3; i++)
			nn3[i] = blkN[i];
		nn3[id3] = 0;
		blkN = nn3;
		for(i = 0; i < n.n; i++){
			cs := n.kids[i];
			if(cs == nil || cs.k != NK_CASE)
				continue;
			for(j := 0; j < cs.n; j++)
				renameLexStmt(cs.kids[j], id3);
		}
		n.iv = id3 + 1;
		for(i = 0; i < n.n; i++){
			cs := n.kids[i];
			if(cs == nil)
				continue;
			for(j := 0; j < cs.n; j++)
				blockRename(cs.kids[j]);
		}
	NK_CASE or NK_PROGRAM =>
		blockRename(n.a);
		for(i := 0; i < n.n; i++)
			blockRename(n.kids[i]);
	* =>
		blockRename(n.a);
		blockRename(n.b);
		blockRename(n.c);
		blockRename(n.d);
		if(n.kids != nil)
			for(i := 0; i < n.n; i++)
				blockRename(n.kids[i]);
	}
}

# push the aliases of a block's lexical declarations (id = n.iv - 1)
pushLexAliases(c: ref CC, id: int)
{
	if(id < 0 || id >= len blkStart)
		return;
	for(k := 0; k < blkN[id]; k++)
		pushAlias(c, blkOrig[blkStart[id] + k],
			blkHidden[blkStart[id] + k]);
}

popLexAliases(c: ref CC, id: int)
{
	if(id < 0 || id >= len blkStart)
		return;
	for(k := 0; k < blkN[id]; k++)
		popAlias(c);
}

# strict code forbids function declarations inside blocks
strictBlockFn(n: ref Node): int
{
	if(n == nil)
		return 0;
	case n.k {
	NK_BLOCK =>
		for(i := 0; i < n.n; i++){
			k := n.kids[i];
			if(k == nil)
				continue;
			if(k.k == NK_FUNCDECL)
				return 1;
		}
		for(i = 0; i < n.n; i++)
			if(strictBlockFn(n.kids[i]))
				return 1;
	NK_IF or NK_WHILE or NK_DOWHILE or NK_LABEL or NK_FOR or NK_FORIN =>
		if(strictBlockFn(n.b))
			return 1;
		if(strictBlockFn(n.c))
			return 1;
		if(strictBlockFn(n.d))
			return 1;
	NK_TRY =>
		if(strictBlockFn(n.a) || strictBlockFn(n.b) ||
		   strictBlockFn(n.c))
			return 1;
	NK_SWITCH or NK_CASE or NK_PROGRAM =>
		for(i := 0; i < n.n; i++)
			if(strictBlockFn(n.kids[i]))
				return 1;
	}
	return 0;
}

pushPrivBind(c: ref CC, name: string, pk: int, isset: int)
{
	if(pk == 0 && evalprivhas(name) != 0){
		nm := name;
		if(isset != 0 && evalprivhas(name + "<set>") != 0)
			nm = name + "<set>";
		emitPrivBind(c, nm);
		return;
	}
	if(isset != 0){
		if((pk & 8) != 0)
			loadName(c, name + " <s>");
		else if((pk & 4) != 0)
			loadName(c, name + " <g>");
		else
			loadName(c, name);
	}else{
		if((pk & 4) != 0)
			loadName(c, name + " <g>");
		else
			loadName(c, name);
	}
}

genAssign(c: ref CC, n: ref Node)
{
	t := n.a;
	if(t != nil && t.k == NK_CALL){
		genExpr(c, t);
		emitop(c, "drop");
		emitThrowRef(c, "invalid assignment target");
		return;
	}
	if(n.iv == 1 && t != nil &&
	   (t.k == NK_ARRAY || t.k == NK_OBJECT)){
		# destructuring assignment: value is the right-hand side
		genExpr(c, n.b);
		tt := newtemp(c);
		putloc(c, tt);
		genBind(c, t, tt);
		getloc(c, tt);
		return;
	}
	if(t != nil && t.k == NK_PRIVMEMBER){
		pk := pkind(c, t.s);
		objl := newtemp(c);
		genExpr(c, t.a);
		putloc(c, objl);
		if(n.s == "&&=" || n.s == "||=" || n.s == "??="){
			bget := newtemp(c);
			pushPrivBind(c, t.s, pk, 0);
			putloc(c, bget);
			emitopatom(c, "get_var",
				atomid(rc, "__privget"));
			getloc(c, objl);
			getloc(c, bget);
			emitop(c, "call2");
			emitop(c, "dup");
			jskip := 0;
			if(n.s == "&&=")
				jskip = emitjump(c, "if_false");
			else if(n.s == "||=")
				jskip = emitjump(c, "if_true");
			else{
				emitop(c, "is_undefined_or_null");
				jskip = emitjump(c, "if_false");
			}
			emitop(c, "drop");
			bset := newtemp(c);
			pushPrivBind(c, t.s, pk, 1);
			putloc(c, bset);
			emitopatom(c, "get_var",
				atomid(rc, "__privset"));
			getloc(c, objl);
			getloc(c, bset);
			genExpr(c, n.b);
			emitop(c, "call3");
			patch(c, jskip);
			return;
		}
		if(n.s != "="){
			bget2 := newtemp(c);
			pushPrivBind(c, t.s, pk, 0);
			putloc(c, bget2);
			emitopatom(c, "get_var",
				atomid(rc, "__privget"));
			getloc(c, objl);
			getloc(c, bget2);
			emitop(c, "call2");
			genExpr(c, n.b);
			op := binop(n.s[0:len n.s - 1]);
			if(op == ""){
				c.err = "unsupported compound assignment";
				return;
			}
			emitop(c, op);
			vt := newtemp(c);
			putloc(c, vt);
			bset2 := newtemp(c);
			pushPrivBind(c, t.s, pk, 1);
			putloc(c, bset2);
			emitopatom(c, "get_var",
				atomid(rc, "__privset"));
			getloc(c, objl);
			getloc(c, bset2);
			getloc(c, vt);
			emitop(c, "call3");
			return;
		}
		bset3 := newtemp(c);
		pushPrivBind(c, t.s, pk, 1);
		putloc(c, bset3);
		emitopatom(c, "get_var", atomid(rc, "__privset"));
		getloc(c, objl);
		getloc(c, bset3);
		genExpr(c, n.b);
		emitop(c, "call3");
		return;
	}
	if(t != nil && t.k == NK_MEMBER && t.a.k == NK_SUPER){
		am := newtemp(c);
		loadThisChecked(c);
		putloc(c, am);
		sm := newtemp(c);
		getloc(c, am);
		emitHome(c);
		emitop(c, "get_super");
		putloc(c, sm);
		if(n.s == "&&=" || n.s == "||=" || n.s == "??="){
			getloc(c, am);
			getloc(c, sm);
			emitopatom(c, "push_atom_value",
				atomid(rc, t.s));
			emitop(c, "get_super_value");
			emitop(c, "dup");
			jskm := 0;
			if(n.s == "&&=")
				jskm = emitjump(c, "if_false");
			else if(n.s == "||=")
				jskm = emitjump(c, "if_true");
			else{
				emitop(c, "is_undefined_or_null");
				jskm = emitjump(c, "if_false");
			}
			emitop(c, "drop");
			vm := newtemp(c);
			genExpr(c, n.b);
			putloc(c, vm);
			getloc(c, am);
			getloc(c, sm);
			emitopatom(c, "push_atom_value",
				atomid(rc, t.s));
			getloc(c, vm);
			emitop(c, "put_super_value");
			getloc(c, vm);
			patch(c, jskm);
			return;
		}
		vm2 := newtemp(c);
		if(n.s != "="){
			getloc(c, am);
			getloc(c, sm);
			emitopatom(c, "push_atom_value",
				atomid(rc, t.s));
			emitop(c, "get_super_value");
			genExpr(c, n.b);
			opm2 := binop(n.s[0:len n.s - 1]);
			if(opm2 == ""){
				c.err = "unsupported compound assignment";
				return;
			}
			emitop(c, opm2);
			putloc(c, vm2);
		}else{
			genExpr(c, n.b);
			putloc(c, vm2);
		}
		getloc(c, am);
		getloc(c, sm);
		emitopatom(c, "push_atom_value", atomid(rc, t.s));
		getloc(c, vm2);
		emitop(c, "put_super_value");
		getloc(c, vm2);
		return;
	}
	if(t != nil && t.k == NK_INDEX && t.a.k == NK_SUPER){
		ath := newtemp(c);
		loadThisChecked(c);
		putloc(c, ath);
		kt := newtemp(c);
		genExpr(c, t.b);
		putloc(c, kt);
		sbt := newtemp(c);
		getloc(c, ath);
		emitHome(c);
		emitop(c, "get_super");
		putloc(c, sbt);
		if(n.s == "&&=" || n.s == "||=" || n.s == "??="){
			getloc(c, kt);
			emitop(c, "to_propkey");
			putloc(c, kt);
			getloc(c, ath);
			getloc(c, sbt);
			getloc(c, kt);
			emitop(c, "get_super_value");
			emitop(c, "dup");
			jski := 0;
			if(n.s == "&&=")
				jski = emitjump(c, "if_false");
			else if(n.s == "||=")
				jski = emitjump(c, "if_true");
			else{
				emitop(c, "is_undefined_or_null");
				jski = emitjump(c, "if_false");
			}
			emitop(c, "drop");
			vtl := newtemp(c);
			genExpr(c, n.b);
			putloc(c, vtl);
			getloc(c, ath);
			getloc(c, sbt);
			getloc(c, kt);
			getloc(c, vtl);
			emitop(c, "put_super_value");
			getloc(c, vtl);
			patch(c, jski);
			return;
		}
		vt := newtemp(c);
		if(n.s != "="){
			getloc(c, kt);
			emitop(c, "to_propkey");
			putloc(c, kt);
			getloc(c, ath);
			getloc(c, sbt);
			getloc(c, kt);
			emitop(c, "get_super_value");
			genExpr(c, n.b);
			opi := binop(n.s[0:len n.s - 1]);
			if(opi == ""){
				c.err = "unsupported compound assignment";
				return;
			}
			emitop(c, opi);
			putloc(c, vt);
		}else{
			genExpr(c, n.b);
			putloc(c, vt);
			getloc(c, kt);
			emitop(c, "to_propkey");
			putloc(c, kt);
		}
		getloc(c, ath);
		getloc(c, sbt);
		getloc(c, kt);
		getloc(c, vt);
		emitop(c, "put_super_value");
		getloc(c, vt);
		return;
	}
	if(t != nil && t.k == NK_IDENT){
		if(useWith(c, t.s)){
			btmp := newtemp(c);
			ktmp := newtemp(c);
			vtmp := newtemp(c);
			emitWithRef(c, t.s);
			putloc(c, ktmp);
			putloc(c, btmp);
			if(n.s == "="){
				genExpr(c, n.b);
				if(t.paren == 0)
					infername(c, n.b, t.s);
				putloc(c, vtmp);
				getloc(c, btmp);
				getloc(c, ktmp);
				getloc(c, vtmp);
				emitop(c, "put_ref_value");
				getloc(c, vtmp);
				return;
			}
			if(n.s == "&&=" || n.s == "||=" || n.s == "??="){
				getloc(c, btmp);
				getloc(c, ktmp);
				emitop(c, "get_ref_value");
				oldtmp := newtemp(c);
				putloc(c, oldtmp);
				emitop(c, "drop");
				emitop(c, "drop");
				getloc(c, oldtmp);
				emitop(c, "dup");
				jskipw: int;
				if(n.s == "&&=")
					jskipw = emitjump(c,
						"if_false");
				else if(n.s == "||=")
					jskipw = emitjump(c,
						"if_true");
				else{
					emitop(c,
					 "is_undefined_or_null");
					jskipw = emitjump(c,
						"if_false");
				}
				emitop(c, "drop");
				genExpr(c, n.b);
				putloc(c, vtmp);
				getloc(c, btmp);
				getloc(c, ktmp);
				getloc(c, vtmp);
				emitop(c, "put_ref_value");
				getloc(c, vtmp);
				patch(c, jskipw);
				return;
			}
			getloc(c, btmp);
			getloc(c, ktmp);
			emitop(c, "get_ref_value");
			oldtmp2 := newtemp(c);
			putloc(c, oldtmp2);
			emitop(c, "drop");
			emitop(c, "drop");
			getloc(c, oldtmp2);
			genExpr(c, n.b);
			opw := binop(n.s[0:len n.s - 1]);
			if(opw == ""){
				c.err = "unsupported compound assignment";
				return;
			}
			emitop(c, opw);
			putloc(c, vtmp);
			getloc(c, btmp);
			getloc(c, ktmp);
			getloc(c, vtmp);
			emitop(c, "put_ref_value");
			getloc(c, vtmp);
			return;
		}
		if(n.s == "="){
			if(c.evaldyn != 0){
				(dk, didx) := resolve(c, t.s);
				if(dk == 0 || dk == 3){
					emitopatom(c, "get_var",
						atomid(rc, "__dynref"));
					pushstr(c, t.s);
					emitop(c, "call1");
					rt := newtemp(c);
					putloc(c, rt);
					if(n.b != nil && n.b.k == NK_CLASS &&
					   n.b.s == "" && t.paren == 0)
						pendingclassname = t.s;
					genExpr(c, n.b);
					if(t.paren == 0)
						infername(c, n.b, t.s);
					vt := newtemp(c);
					putloc(c, vt);
					getloc(c, rt);
					emitop(c, "undefined");
					getloc(c, vt);
					emitop(c, "put_ref_value");
					getloc(c, vt);
					return;
				}
			}
			if(c.strict != 0){
				(ckg, cixg) := resolve(c, t.s);
				if(ckg == 0)
					emitopatom(c, "check_var",
						atomid(rc, t.s));
			}
			if(n.b != nil && n.b.k == NK_CLASS &&
			   n.b.s == "" && t.paren == 0)
				pendingclassname = t.s;
			genExpr(c, n.b);
			if(t.paren == 0)
				infername(c, n.b, t.s);
			if(immutableName(c, t.s) != 0){
				if(c.strict != 0){
					emitopatom(c, "throw_error",
						atomid(rc, t.s));
					emitb(c, 0);
				}
				return;
			}
			if(lookupconst(c, t.s) != 0){
				emitopatom(c, "throw_error",
					atomid(rc, t.s));
				emitb(c, 0);
				return;
			}
			storeName(c, t.s, 1);
			return;
		}
		if(n.s == "&&=" || n.s == "||=" || n.s == "??="){
			if(c.evaldyn != 0){
				(dkl, didxl) := resolve(c, t.s);
				if(dkl == 0 || dkl == 3){
					emitopatom(c, "get_var",
						atomid(rc, "__dynref"));
					pushstr(c, t.s);
					emitop(c, "call1");
					rtl := newtemp(c);
					putloc(c, rtl);
					getloc(c, rtl);
					emitop(c, "undefined");
					emitop(c, "get_ref_value");
					oldl := newtemp(c);
					putloc(c, oldl);
					emitop(c, "drop");
					emitop(c, "drop");
					getloc(c, oldl);
					emitop(c, "dup");
					jskipl := 0;
					if(n.s == "&&=")
						jskipl = emitjump(c,
							"if_false");
					else if(n.s == "||=")
						jskipl = emitjump(c,
							"if_true");
					else{
						emitop(c,
						 "is_undefined_or_null");
						jskipl = emitjump(c,
							"if_false");
					}
					emitop(c, "drop");
					genExpr(c, n.b);
					if(t.paren == 0)
						infername(c, n.b, t.s);
					vtl := newtemp(c);
					putloc(c, vtl);
					getloc(c, rtl);
					emitop(c, "undefined");
					getloc(c, vtl);
					emitop(c, "put_ref_value");
					getloc(c, vtl);
					patch(c, jskipl);
					return;
				}
			}
			loadName(c, t.s);
			emitop(c, "dup");
			jskip: int;
			if(n.s == "&&=")
				jskip = emitjump(c, "if_false");
			else if(n.s == "||=")
				jskip = emitjump(c, "if_true");
			else{
				emitop(c, "is_undefined_or_null");
				jskip = emitjump(c, "if_false");
			}
			emitop(c, "drop");
			genExpr(c, n.b);
			if(t.paren == 0)
				infername(c, n.b, t.s);
			if(lookupconst(c, t.s) != 0){
				emitopatom(c, "throw_error",
					atomid(rc, t.s));
				emitb(c, 0);
				patch(c, jskip);
				return;
			}
			if(immutableName(c, t.s) != 0){
				if(c.strict != 0){
					emitopatom(c, "throw_error",
						atomid(rc, t.s));
					emitb(c, 0);
				}
				patch(c, jskip);
				return;
			}
			storeName(c, t.s, 1);
			patch(c, jskip);
			return;
		}
		if(c.evaldyn != 0){
			(dkc, didxc) := resolve(c, t.s);
			if(dkc == 0 || dkc == 3){
				emitopatom(c, "get_var",
					atomid(rc, "__dynref"));
				pushstr(c, t.s);
				emitop(c, "call1");
				rtc := newtemp(c);
				putloc(c, rtc);
				getloc(c, rtc);
				emitop(c, "undefined");
				emitop(c, "get_ref_value");
				oldc := newtemp(c);
				putloc(c, oldc);
				emitop(c, "drop");
				emitop(c, "drop");
				getloc(c, oldc);
				genExpr(c, n.b);
				opc := binop(n.s[0:len n.s - 1]);
				if(opc == ""){
					c.err = "unsupported compound assignment";
					return;
				}
				emitop(c, opc);
				vtc := newtemp(c);
				putloc(c, vtc);
				getloc(c, rtc);
				emitop(c, "undefined");
				getloc(c, vtc);
				emitop(c, "put_ref_value");
				getloc(c, vtc);
				return;
			}
		}
		loadName(c, t.s);
		genExpr(c, n.b);
		op := binop(n.s[0:len n.s - 1]);
		if(op == ""){
			c.err = "unsupported compound assignment";
			return;
		}
		emitop(c, op);
		if(lookupconst(c, t.s) != 0){
			emitopatom(c, "throw_error", atomid(rc, t.s));
			emitb(c, 0);
			return;
		}
		storeName(c, t.s, 1);
		return;
	}
	if(t != nil && t.k == NK_MEMBER){
		objm := newtemp(c);
		genExpr(c, t.a);
		putloc(c, objm);
		if(n.s == "&&=" || n.s == "||=" || n.s == "??="){
			getloc(c, objm);
			emitopatom(c, "get_field", atomid(rc, t.s));
			emitop(c, "dup");
			jskip3: int;
			if(n.s == "&&=")
				jskip3 = emitjump(c, "if_false");
			else if(n.s == "||=")
				jskip3 = emitjump(c, "if_true");
			else{
				emitop(c, "is_undefined_or_null");
				jskip3 = emitjump(c, "if_false");
			}
			emitop(c, "drop");
			genExpr(c, n.b);
			valm := newtemp(c);
			putloc(c, valm);
			getloc(c, objm);
			getloc(c, valm);
			emitPutField(c, t.s);
			getloc(c, valm);
			patch(c, jskip3);
			return;
		}
		valm2 := newtemp(c);
		if(n.s != "="){
			getloc(c, objm);
			emitopatom(c, "get_field", atomid(rc, t.s));
			genExpr(c, n.b);
			opm := binop(n.s[0:len n.s - 1]);
			if(opm == ""){
				c.err = "unsupported compound assignment";
				return;
			}
			emitop(c, opm);
			putloc(c, valm2);
		}else{
			genExpr(c, n.b);
			putloc(c, valm2);
		}
		getloc(c, objm);
		getloc(c, valm2);
		emitPutField(c, t.s);
		getloc(c, valm2);
		return;
	}
	if(t != nil && t.k == NK_INDEX){
		obji := newtemp(c);
		genExpr(c, t.a);
		putloc(c, obji);
		keyi := newtemp(c);
		genExpr(c, t.b);
		putloc(c, keyi);
		if(n.s != "="){
			getloc(c, obji);
			emitop(c, "to_object");
			emitop(c, "drop");
			getloc(c, keyi);
			emitop(c, "to_propkey");
			putloc(c, keyi);
		}
		if(n.s == "&&=" || n.s == "||=" || n.s == "??="){
			getloc(c, obji);
			getloc(c, keyi);
			emitop(c, "get_array_el");
			emitop(c, "dup");
			jskip4: int;
			if(n.s == "&&=")
				jskip4 = emitjump(c, "if_false");
			else if(n.s == "||=")
				jskip4 = emitjump(c, "if_true");
			else{
				emitop(c, "is_undefined_or_null");
				jskip4 = emitjump(c, "if_false");
			}
			emitop(c, "drop");
			genExpr(c, n.b);
			vali := newtemp(c);
			putloc(c, vali);
			getloc(c, obji);
			getloc(c, keyi);
			getloc(c, vali);
			emitop(c, "put_array_el");
			getloc(c, vali);
			patch(c, jskip4);
			return;
		}
		vali2 := newtemp(c);
		if(n.s != "="){
			getloc(c, obji);
			getloc(c, keyi);
			emitop(c, "get_array_el");
			genExpr(c, n.b);
			opi := binop(n.s[0:len n.s - 1]);
			if(opi == ""){
				c.err = "unsupported compound assignment";
				return;
			}
			emitop(c, opi);
			putloc(c, vali2);
		}else{
			genExpr(c, n.b);
			putloc(c, vali2);
		}
		getloc(c, obji);
		getloc(c, keyi);
		getloc(c, vali2);
		emitop(c, "put_array_el");
		getloc(c, vali2);
		return;
	}
	c.err = "invalid assignment target";
}

loopHeadTDZ(c: ref CC, tgt: ref Node): int
{
	if(tgt == nil || tgt.k != NK_VAR || tgt.s == "var")
		return 0;
	cnt := 0;
	for(lhi := 0; lhi < tgt.n; lhi++){
		d := tgt.kids[lhi];
		if(d == nil)
			continue;
		names: array of string = nil;
		if(d.a != nil &&
		   (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT))
			names = patAllNames(nil, d.a);
		else if(d.s != ""){
			names = array[1] of string;
			names[0] = d.s;
		}
		for(lhj := 0; lhj < len names; lhj++){
			orig := dispname(c, names[lhj]);
			ts := newtemp(c);
			emitopatom(c, "get_var", atomid(rc, "__tdz"));
			putloc(c, ts);
			marklex(c, c.vars[ts]);
			pushAlias(c, orig, c.vars[ts]);
			cnt++;
		}
	}
	return cnt;
}

genForIn(c: ref CC, n: ref Node)
{
	cptreset(c);
	if(n.iv > 0)
		pushLexAliases(c, n.iv - 1);
	tgt := n.a;
	if(n.s != "of" && tgt != nil &&
	   tgt.k == NK_VAR && tgt.n >= 1 &&
	   tgt.kids[0].b != nil){
		d0 := tgt.kids[0];
		genExpr(c, d0.b);
		infername(c, d0.b, d0.s);
		storeName(c, d0.s, 0);
		if(tgt.s == "var")
			emitdynset(c, d0.s);
	}
	ntdz := loopHeadTDZ(c, tgt);
	genExpr(c, n.b);
	for(tdi := 0; tdi < ntdz; tdi++)
		popAlias(c);
	isof := n.s == "of";
	if(n.fa != 0)
		emitop(c, "for_await_of_start");
	else if(isof)
		emitop(c, "for_of_start");
	else
		emitop(c, "for_in_start");
	jnext := emitjump(c, "goto");
	bodytop := c.ncode;
	ctrlpush(c, 1);
	lpidx := c.nctrl - 1;
	ifc := ref FinCtx;
	ifc.d = lpidx + 1;
	ifc.pos = nil;
	ifc.npos = 0;
	ifc.inbody = 0;
	ifc.foruse = 0;
	ifc.usemarker = 0;
	ifc.forlevel = c.nfor;
	ifc.itclose = 1;
	if(isof == 0)
		ifc.itclose = 2;
	ifc.loopidx = lpidx;
	ifc.dropmarker = 0;
	pushfin(c, ifc);
	isusing := tgt != nil && tgt.k == NK_VAR &&
		tgt.n >= 1 && tgt.usingk != 0;
	u: UsingCtx;
	if(tgt != nil && tgt.k == NK_VAR && tgt.n >= 1){
		d := tgt.kids[0];
		if(d.a != nil && (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT)){
			tt := newtemp(c);
			putloc(c, tt);
			genBind(c, d.a, tt);
			if(tgt.s == "var")
				emitPatDyn(c, d.a);
		}else{
			if(tgt.s == "var")
				storeName(c, d.s, 0);
			else
				storeNameInit(c, d.s, 0);
			if(tgt.s == "var")
				emitdynset(c, d.s);
		}
	}else if(tgt != nil && (tgt.k == NK_ARRAY || tgt.k == NK_OBJECT) &&
	   tgt.iv == 1){
		tt := newtemp(c);
		putloc(c, tt);
		genBind(c, tgt, tt);
	}else if(tgt != nil && tgt.k == NK_IDENT)
		storeName(c, tgt.s, 0);
	else if(tgt != nil && tgt.k == NK_MEMBER){
		if(tgt.a != nil && tgt.a.k == NK_SUPER){
			tgv := newtemp(c);
			putloc(c, tgv);
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			emitopatom(c, "push_atom_value",
				atomid(rc, tgt.s));
			getloc(c, tgv);
			emitop(c, "put_super_value");
		}else{
			genExpr(c, tgt.a);
			emitop(c, "swap");
			emitPutField(c, tgt.s);
		}
	}else if(tgt != nil && tgt.k == NK_INDEX){
		tgiv := newtemp(c);
		putloc(c, tgiv);
		if(tgt.a != nil && tgt.a.k == NK_SUPER){
			loadThisChecked(c);
			emitHome(c);
			emitop(c, "get_super");
			genExpr(c, tgt.b);
			emitop(c, "to_propkey");
			getloc(c, tgiv);
			emitop(c, "put_super_value");
		}else{
			genExpr(c, tgt.a);
			genExpr(c, tgt.b);
			emitop(c, "to_propkey");
			getloc(c, tgiv);
			emitop(c, "put_array_el");
		}
	}else if(tgt != nil && tgt.k == NK_PRIVMEMBER){
		tgpv := newtemp(c);
		putloc(c, tgpv);
		tgpk := pkind(c, tgt.s);
		tgb := newtemp(c);
		pushPrivBind(c, tgt.s, tgpk, 1);
		putloc(c, tgb);
		emitopatom(c, "get_var", atomid(rc, "__privset"));
		genExpr(c, tgt.a);
		getloc(c, tgb);
		getloc(c, tgpv);
		emitop(c, "call3");
		emitop(c, "drop");
	}else if(tgt != nil && tgt.k == NK_CALL){
		emitop(c, "drop");
		genExpr(c, tgt);
		emitop(c, "drop");
		emitThrowRef(c, "invalid assignment target");
	}else if(tgt != nil && !isusing){
		c.err = "unsupported for-in target";
		return;
	}
	if(isusing){
		u = usingBegin(c, tgt.usingk == 2);
		emitUsingAdd(c, tgt.kids[0].s, tgt.usingk == 2);
	}
	gen(c, n.d);
	if(isusing)
		usingEnd(c, u);
	if(c.nctrl > 0)
		c.ctrls[c.nctrl - 1].ctarget = c.ncode;
	closeLexHead(c, tgt);
	lnext := c.ncode;
	if(n.fa != 0){
		emitop(c, "for_await_of_next");
		emitop(c, "await");
		emitop(c, "iterator_get_value_done");
	}else if(isof){
		emitop(c, "for_of_next");
		emitb(c, 0);
	}else
		emitop(c, "for_in_next");
	jback := emitjump(c, "if_false");
	patchto(c, jback, bodytop);
	emitop(c, "drop");
	if(isof)
		emitop(c, "iterator_close");
	else
		emitop(c, "drop");
	ctrlpop(c);
	if(c.nfin > 0)
		c.nfin--;
	patchto(c, jnext, lnext);
	if(n.iv > 0)
		popLexAliases(c, n.iv - 1);
}


genCatchBody(c: ref CC, n: ref Node)
{
	# exception value is on the stack
	if(n.d != nil && (n.d.k == NK_ARRAY || n.d.k == NK_OBJECT)){
		tt := newtemp(c);
		putloc(c, tt);
		pushCatchAliases(c, n.iv);
		genBind(c, n.d, tt);
		gen(c, n.b);
		popCatchAliases(c, n.iv);
	}else if(n.d != nil){
		storeName(c, n.s, 0);
		pushAlias(c, n.d.s, n.s);
		gen(c, n.b);
		popAlias(c);
	}else{
		emitop(c, "drop");
		gen(c, n.b);
	}
}

genTry(c: ref CC, n: ref Node)
{
	# try/catch uses the VM's catch opcodes; finally is called through
	# gosub from every exit and from the exception rethrow path
	cptreset(c);
	if(n.c == nil){
		emitop(c, "catch");
		pos := c.ncode;
		emit32(c, 0);
		pushDropMarker(c);
		gen(c, n.a);
		emitop(c, "nip_catch");
		c.nfin--;
		jend := emitjump(c, "goto");
		patch(c, pos);
		if(n.b != nil){
			cptreset(c);
			genCatchBody(c, n);
		}
		patch(c, jend);
		return;
	}
	fc := ref FinCtx;
	fc.d = c.nctrl;
	fc.pos = nil;
	fc.npos = 0;
	fc.inbody = 0;
	fc.foruse = 0;
	fc.usemarker = 0;
	fc.forlevel = c.nfor;
	fc.itclose = 0;
	fc.loopidx = -1;
	fc.dropmarker = 0;
	pushfin(c, fc);
	# outer catch marker handles exceptions leaving the try/catch part
	emitop(c, "catch");
	hpos := c.ncode;
	emit32(c, 0);
	pushDropMarker(c);
	if(n.b != nil){
		emitop(c, "catch");
		cpos := c.ncode;
		emit32(c, 0);
		pushDropMarker(c);
		gen(c, n.a);
		emitop(c, "nip_catch");
		c.nfin--;
		jcatch := emitjump(c, "goto");
		patch(c, cpos);
		cptreset(c);
		genCatchBody(c, n);
		patch(c, jcatch);
	}else
		gen(c, n.a);
	emitop(c, "nip_catch");
	c.nfin--;
	# normal path: run finally then continue after the try statement
	gp := emitgosub(c);
	addfinpos(fc, gp);
	jnorm := emitjump(c, "goto");
	# exception path: save exception, run finally, rethrow
	patch(c, hpos);
	etmp := newtemp(c);
	putloc(c, etmp);
	gp2 := emitgosub(c);
	addfinpos(fc, gp2);
	getloc(c, etmp);
	emitop(c, "throw");
	lfin := c.ncode;
	for(i := 0; i < fc.npos; i++)
		patchto(c, fc.pos[i], lfin);
	save := newtemp(c);
	if(c.retloc >= 0){
		getloc(c, c.retloc);
		putloc(c, save);
		emitop(c, "undefined");
		putloc(c, c.retloc);
	}
	fc.inbody = 1;
	gen(c, n.c);
	fc.inbody = 0;
	c.nfin--;
	if(c.retloc >= 0){
		getloc(c, save);
		putloc(c, c.retloc);
	}
	emitop(c, "ret");
	patch(c, jnorm);
}

genSwitch(c: ref CC, n: ref Node)
{
	cptreset(c);
	genExpr(c, n.a);
	putloc(c, c.t0);
	if(n.iv > 0)
		pushLexAliases(c, n.iv - 1);
	oldhf := c.hoistfn;
	c.hoistfn = 1;
	for(si0 := 0; si0 < n.n; si0++){
		cs0 := n.kids[si0];
		if(cs0 == nil)
			continue;
		for(sj0 := 0; sj0 < cs0.n; sj0++)
			if(cs0.kids[sj0] != nil &&
			   cs0.kids[sj0].k == NK_FUNCDECL)
				gen(c, cs0.kids[sj0]);
	}
	c.hoistfn = oldhf;
	cases := n.n;
	bodyjump := array[cases] of int;
	defidx := -1;
	for(i := 0; i < cases; i++){
		cs := n.kids[i];
		if(cs.a != nil){
			getloc(c, c.t0);
			genExpr(c, cs.a);
			emitop(c, "strict_eq");
			bodyjump[i] = emitjump(c, "if_true");
		}else{
			defidx = i;
			bodyjump[i] = -1;
		}
	}
	nomatch := emitjump(c, "goto");
	ctrlpush(c, 0);
	c.blockdepth++;
	defstart := -1;
	for(i = 0; i < cases; i++){
		if(bodyjump[i] >= 0)
			patch(c, bodyjump[i]);
		if(i == defidx)
			defstart = c.ncode;
		cs := n.kids[i];
		for(j := 0; j < cs.n; j++){
			if(cs.kids[j] == nil)
				continue;
			if(cs.kids[j].k == NK_FUNCDECL){
				if(cs.kids[j].iv == 1)
					emitAnnexCopy(c, cs.kids[j]);
				continue;
			}
			gen(c, cs.kids[j]);
		}
	}
	c.blockdepth--;
	if(defidx >= 0)
		patchto(c, nomatch, defstart);
	else
		patch(c, nomatch);
	ctrlpop(c);
	if(n.iv > 0)
		popLexAliases(c, n.iv - 1);
}


# body var bindings that shadow parameters or arguments start with the
# parameter environment's value (FunctionDeclarationInstantiation)
initBodyVarCopies(fc: ref CC)
{
	for(pbi := 0; pbi < fc.npb; pbi++){
		orig := fc.pborig[pbi];
		isparam := 0;
		for(pi := 0; pi < fc.nparam; pi++)
			if(fc.params[pi] == orig)
				isparam = 1;
		if(isparam == 0 &&
		   !(orig == "arguments" && fc.isarrow == 0))
			continue;
		hidx := addvar(fc, fc.pbhidden[pbi]);
		loadName(fc, orig);
		putloc(fc, hidx);
	}
}

genFunc(c: ref CC, n: ref Node): JsRead->V
{
	oldev := evallow;
	if(n.k != NK_ARROW)
		evallow = evallow | EV_NEWTARGET | EV_ARGUMENTS;
	if((n.iv & F_METHOD) != 0)
		evallow = evallow | EV_SUPERPROP;
	flen := 0;
	countfl := 1;
	for(fi := 0; fi < n.n; fi++){
		fk := n.kids[fi];
		if(fk.iv == 1 ||
		   (fk.a != nil && fk.a.k == NK_ASSIGN))
			countfl = 0;
		else if(countfl != 0)
			flen++;
	}
	fc := ccnew(c);
	fc.direct = c.direct;
	fc.strict = c.strict;
	isarrow := 0;
	if(n.k == NK_ARROW){
		fc.isarrow = 1;
		isarrow = 1;
		if(c.fieldsidx >= 0)
			fc.fieldsidx = c.fieldsidx;
	}
	if(isarrow == 0 || (oldev & EV_ARGUMENTS) != 0)
		fc.allowargs = 1;
	for(i := 0; i < n.n; i++)
		addparam(fc, n.kids[i].s);
	captureWiths(fc, c);
	for(i = 0; i < n.n; i++)
		if(n.kids[i].a != nil)
			collectPat(fc, n.kids[i].a);
	body := n.a;
	if(c.evaldyn != 0)
		fc.evaldyn = 1;
	if(scanDirectEval(body) != 0)
		fc.evaldyn = 1;
	for(pdi := 0; pdi < n.n; pdi++)
		if(n.kids[pdi] != nil &&
		   scanDirectEval(n.kids[pdi].a) != 0)
			fc.evaldyn = 1;
	isexpr := isarrow != 0 && n.s == "expr";
	if(!isexpr && body != nil && body.k == NK_BLOCK){
		for(di := 0; di < body.n; di++){
			st := body.kids[di];
			if(st == nil || st.k != NK_STR)
				break;
			if(isUseStrictNode(st)){
				fc.strict = 1;
				break;
			}
		}
	}
	nonsimplep := 0;
	for(nsi := 0; nsi < n.n; nsi++)
		if(n.kids[nsi].a != nil || n.kids[nsi].iv == 1)
			nonsimplep = 1;
	if(!isexpr){
		if(nonsimplep != 0){
			renameParamBodyVars(fc, body);
			renameBodyLex(fc, body);
		}
		collectDecls(fc, body);
	}
	if(n.ax != nil)
		for(axi := 0; axi < len n.ax; axi++)
			addvar(fc, n.ax[axi]);
	if(isarrow == 0)
		addvar(fc, " <newtarget>");
	if((n.iv & F_NAMEDEXPR) != 0 && n.s != "" &&
	   !namein(fc.params, fc.nparam, n.s) &&
	   !namein(fc.vars, fc.nvar, n.s)){
		ni := addvar(fc, n.s);
		emitop(fc, "special_object");
		emitb(fc, 2);
		putloc(fc, ni);
		fc.fname = n.s;
	}
	for(i = 0; i < fc.nlex; i++){
		emitopatom(fc, "get_var", atomid(rc, "__tdz"));
		putloc(fc, addvar(fc, fc.lexnames[i]));
	}
	hasvararg := namein(fc.vars, fc.nvar, "arguments");
	if(hasvararg == 0)
		for(pbi0 := 0; pbi0 < fc.npb; pbi0++)
			if(fc.pborig[pbi0] == "arguments")
				hasvararg = 1;
	if(isarrow == 0){
		argidx: int;
		argso := 1;
		if(fc.strict != 0 || nonsimplep != 0)
			argso = 0;
		if(nonsimplep != 0 && hasvararg != 0){
			hargs := addvar(fc, " <parguments>");
			emitop(fc, "special_object");
			emitb(fc, argso);
			putloc(fc, hargs);
			argidx = addvar(fc, "arguments");
			getloc(fc, hargs);
			putloc(fc, argidx);
		}else{
			argidx = addvar(fc, "arguments");
			emitop(fc, "special_object");
			emitb(fc, argso);
			putloc(fc, argidx);
		}
		thisidx := addvar(fc, "this");
		emitop(fc, "push_this");
		putloc(fc, thisidx);
	}
	if(isarrow == 0 && nonsimplep != 0 && hasvararg != 0)
		pushAlias(fc, "arguments", " <parguments>");
	if(isarrow == 0 && (n.iv & F_METHOD) != 0){
		hidx := addvar(fc, " <home>");
		emitop(fc, "special_object");
		emitb(fc, 4);
		putloc(fc, hidx);
	}
	if(isarrow == 0){
		ntidx := addvar(fc, " <newtarget>");
		emitop(fc, "special_object");
		emitb(fc, 3);
		putloc(fc, ntidx);
	}
	# destructured and defaulted parameters are bound after the prologue
	raws: array of int = nil;
	if(nonsimplep != 0){
		fc.paramtdz = 1;
		raws = array[n.n] of int;
		for(i = 0; i < n.n; i++){
			kid := n.kids[i];
			rv := newtemp(fc);
			raws[i] = rv;
			if(kid.iv == 1){
				emitop(fc, "rest");
				emit16(fc, i);
			}else{
				emitop(fc, "get_arg");
				emit16(fc, i);
			}
			putloc(fc, rv);
			emitopatom(fc, "get_var",
				atomid(rc, "__tdz"));
			emitop(fc, "put_arg");
			emit16(fc, i);
		}
	}
	for(i = 0; i < n.n; i++){
		kid := n.kids[i];
		if(nonsimplep != 0){
			tp1 := newtemp(fc);
			getloc(fc, raws[i]);
			putloc(fc, tp1);
			if(kid.a != nil)
				genBind(fc, kid.a, tp1);
			else if(kid.iv == 1){
				getloc(fc, tp1);
				storeName(fc, kid.s, 0);
			}else{
				getloc(fc, tp1);
				storeName(fc, kid.s, 0);
			}
		}else if(kid.a != nil){
			tp1 := newtemp(fc);
			loadName(fc, kid.s);
			putloc(fc, tp1);
			genBind(fc, kid.a, tp1);
		}
	}
	if(nonsimplep != 0)
		initBodyVarCopies(fc);
	if(isarrow == 0 && nonsimplep != 0 && hasvararg != 0)
		popAlias(fc);
	for(pbi := 0; pbi < fc.npb; pbi++)
		pushAlias(fc, fc.pborig[pbi], fc.pbhidden[pbi]);
	if(fc.evaldyn != 0)
		captureEvalScope(fc, c);
	if((n.iv & F_GEN) != 0){
		emitop(fc, "initial_yield");
		if((n.iv & F_ASYNC) != 0)
			fc.isasyncgen = 1;
	}
	if(isexpr){
		genExpr(fc, body);
		emitop(fc, "return");
	}else{
		genBody(fc, body);
		emitop(fc, "undefined");
		emitop(fc, "return");
	}
	evallow = oldev;
	if(fc.err != "" && c.err == "")
		c.err = fc.err;
	nm0 := n.s;
	if(n.k == NK_ARROW)
		nm0 = "";
	f := buildfunc(fc, nm0);
	if(n.src != "")
		f.source = n.src;
	f.ndef = flen;
	if(isarrow != 0 && (oldev & EV_NEWTARGET) != 0)
		f.flags = f.flags | EV_NEWTARGET;
	if(isarrow != 0 && (oldev & EV_SUPERCALL) != 0)
		f.flags = f.flags | EV_SUPERCALL;
	if(isarrow != 0 && (oldev & EV_SUPERPROP) != 0)
		f.flags = f.flags | EV_SUPERPROP;
	if(isarrow == 0)
		f.flags = f.flags | EV_NEWTARGET;
	if((n.iv & F_GEN) != 0)
		f.flags = f.flags | (1 << 4);
	if((n.iv & F_ASYNC) != 0)
		f.flags = f.flags | (1 << 5);
	if(isarrow == 0 && (n.iv & F_ASYNC) == 0 &&
	   (n.iv & F_METHOD) == 0)
		f.flags = f.flags | 1;	# has_prototype: an ordinary function
	if((n.iv & F_METHOD) != 0)
		f.flags = f.flags | EV_SUPERPROP;
	fv: JsRead->V;
	fv.tag = JsRead->VFUNC;
	fv.f = f;
	return fv;
}

buildfunc(c: ref CC, name: string): ref JsRead->Func
{
	f := ref JsRead->Func;
	f.name = name;
	f.rr = rc;
	f.evalcap = 0;
	f.sitegen = compilegen;
	f.flags = 0;
	if(c.isarrow == 0)
		f.flags = f.flags | (1 << 6);	# non-arrow marker
	if(c.iseval != 0)
		f.flags = f.flags | (1 << 7);	# eval frame marker
	if(c.allowargs != 0)
		f.flags = f.flags | EV_ARGUMENTS;
	if(c.evaldyn != 0)
		f.flags = f.flags | (1 << 12);
	f.jsmode = c.strict;
	f.nargs = c.nparam;
	f.nvars = c.nvar;
	f.ndef = c.nparam;
	f.nstack = 512;
	f.nclose = c.ncl;
	f.ncpool = c.ncp;
	f.bclen = c.ncode;
	f.code = array[c.ncode] of byte;
	for(i := 0; i < c.ncode; i++)
		f.code[i] = c.code[i];
	f.cp = array[c.ncp] of JsRead->V;
	for(i = 0; i < c.ncp; i++)
		f.cp[i] = c.cp[i];
	# params occupy the first local slots, then declared vars
	nl := c.nparam + c.nvar;
	fl := array[nl] of JsRead->Local;
	for(i = 0; i < c.nparam; i++){
		fl[i].name = c.params[i];
		fl[i].flags = 2;
	}
	for(i = 0; i < c.nvar; i++){
		fl[c.nparam + i].name = c.vars[i];
		if(islex(c, c.vars[i]) != 0){
			fl[c.nparam + i].flags = 16r20;
			if(isconst(c, c.vars[i]) != 0)
				fl[c.nparam + i].flags = 16r30;
		}
		else if(c.fname != "" && c.vars[i] == c.fname)
			fl[c.nparam + i].flags = 4;
		else if(c.iseval != 0 && c.strict == 0)
			fl[c.nparam + i].flags = 16r80;
	}
	f.locals = fl;
	f.closures = array[c.ncl] of JsRead->Closure;
	for(i = 0; i < c.ncl; i++){
		f.closures[i].name = c.clos[i];
		f.closures[i].idx = c.closidx[i];
		f.closures[i].flags = c.closflags[i];
	}
	return f;
}

# ---------------- classes ----------------

emitFieldsInit(c: ref CC)
{
	loadName(c, " <fields>");
	emitop(c, "dup");
	jf := emitjump(c, "if_false");
	if(c.thislocal >= 0){
		emitop(c, "get_loc_checkthis");
		emit16(c, c.thislocal);
	}else
		emitop(c, "push_this");
	emitop(c, "swap");
	emitop(c, "call_method");
	emit16(c, 0);
	emitop(c, "drop");
	patch(c, jf);
}

# kind: 0 method, 1 base ctor, 2 derived ctor
genClassFunc(c: ref CC, mfn: ref Node, kind: int, fivar: int): JsRead->V
{
	oldev2 := evallow;
	evallow = EV_NEWTARGET | EV_ARGUMENTS | EV_SUPERPROP;
	if(kind == 2)
		evallow = evallow | EV_SUPERCALL;
	fc := ccnew(c);
	fc.strict = 1;
	fc.direct = c.direct;
	fc.allowargs = 1;
	forcePrivCaptures(fc, c);
	fi: int;
	rawsm: array of int = nil;
	nonsimplem := 0;
	flen := 0;
	countfl := 1;
	if(mfn != nil){
		for(fi = 0; fi < mfn.n; fi++){
			fk := mfn.kids[fi];
			addparam(fc, fk.s);
			if(fk.a != nil || fk.iv == 1)
				nonsimplem = 1;
			if(fk.a != nil)
				collectPat(fc, fk.a);
			if(fk.iv == 1 ||
			   (fk.a != nil && fk.a.k == NK_ASSIGN))
				countfl = 0;
			else if(countfl != 0)
				flen++;
		}
	}
	captureWiths(fc, c);
	body: ref Node;
	body = nil;
	if(mfn != nil)
		body = mfn.a;
	if(body != nil && nonsimplem != 0){
		renameParamBodyVars(fc, body);
		renameBodyLex(fc, body);
	}
	if(c.evaldyn != 0)
		fc.evaldyn = 1;
	if(body != nil)
		collectDecls(fc, body);
	if(body != nil && scanDirectEval(body) != 0)
		fc.evaldyn = 1;
	if(mfn != nil)
		for(pdm := 0; pdm < mfn.n; pdm++)
			if(mfn.kids[pdm] != nil &&
			   scanDirectEval(mfn.kids[pdm].a) != 0)
				fc.evaldyn = 1;
	for(fi = 0; fi < fc.nlex; fi++){
		emitopatom(fc, "get_var", atomid(rc, "__tdz"));
		putloc(fc, addvar(fc, fc.lexnames[fi]));
	}
	thisidx := -1;
	if(kind == 0){
		argidx0 := addvar(fc, "arguments");
		emitop(fc, "special_object");
		emitb(fc, 0);
		putloc(fc, argidx0);
		thisidx = addvar(fc, "this");
		emitop(fc, "push_this");
		putloc(fc, thisidx);
	}
	if(kind == 1){
		argidx := addvar(fc, "arguments");
		emitop(fc, "special_object");
		emitb(fc, 0);
		putloc(fc, argidx);
		thisidx = addvar(fc, "this");
		emitop(fc, "push_this");
		putloc(fc, thisidx);
		emitop(fc, "check_ctor");
	}else if(kind == 2){
		argidx2 := addvar(fc, "arguments");
		emitop(fc, "special_object");
		emitb(fc, 0);
		putloc(fc, argidx2);
		thisidx = addvar(fc, "this");
		emitop(fc, "set_loc_uninitialized");
		emit16(fc, thisidx + fc.nparam);
		fc.thislocal = thisidx + fc.nparam;
		fc.derivedctor = 1;
		emitop(fc, "check_ctor");
	}
	{
		# methods and constructors: initialize the home object local
		h := addvar(fc, " <home>");
		emitop(fc, "special_object");
		emitb(fc, 4);
		putloc(fc, h);
	}
	if(kind == 1 && fivar >= 0)
		emitFieldsInit(fc);
	if(kind == 2 && fivar >= 0)
		fc.fieldsidx = fivar;
	if(kind == 2 && mfn == nil){
		emitop(fc, "special_object");
		emitb(fc, 2);
		emitop(fc, "get_super");
		emitop(fc, "special_object");
		emitb(fc, 3);
		emitop(fc, "special_object");
		emitb(fc, 1);
		emitop(fc, "apply");
		emit16(fc, 1);
		emitop(fc, "put_loc_check_init");
		emit16(fc, thisidx + fc.nparam);
		if(fivar >= 0)
			emitFieldsInit(fc);
	}
	ntci := addvar(fc, " <newtarget>");
	emitop(fc, "special_object");
	emitb(fc, 3);
	putloc(fc, ntci);
	if(kind == 2){
		sfci := addvar(fc, " <superfunc>");
		emitop(fc, "special_object");
		emitb(fc, 2);
		putloc(fc, sfci);
	}
	if(mfn != nil){
		if(nonsimplem != 0){
			fc.paramtdz = 1;
			rawsm = array[mfn.n] of int;
			for(fi = 0; fi < mfn.n; fi++){
				kid0 := mfn.kids[fi];
				rv0 := newtemp(fc);
				rawsm[fi] = rv0;
				if(kid0.iv == 1){
					emitop(fc, "rest");
					emit16(fc, fi);
				}else{
					emitop(fc, "get_arg");
					emit16(fc, fi);
				}
				putloc(fc, rv0);
				emitopatom(fc, "get_var",
					atomid(rc, "__tdz"));
				emitop(fc, "put_arg");
				emit16(fc, fi);
			}
		}
		for(fi = 0; fi < mfn.n; fi++){
			kid := mfn.kids[fi];
			if(nonsimplem != 0){
				tp1 := newtemp(fc);
				getloc(fc, rawsm[fi]);
				putloc(fc, tp1);
				if(kid.a != nil)
					genBind(fc, kid.a, tp1);
				else{
					getloc(fc, tp1);
					storeName(fc, kid.s, 0);
				}
			}else if(kid.a != nil){
				tp1 := newtemp(fc);
				loadName(fc, kid.s);
				putloc(fc, tp1);
				genBind(fc, kid.a, tp1);
			}
		}
		if((mfn.iv & F_GEN) != 0){
			emitop(fc, "initial_yield");
			if((mfn.iv & F_ASYNC) != 0)
				fc.isasyncgen = 1;
		}
	}
	if(nonsimplem != 0)
		initBodyVarCopies(fc);
	for(pbm := 0; pbm < fc.npb; pbm++)
		pushAlias(fc, fc.pborig[pbm], fc.pbhidden[pbm]);
	if(fc.evaldyn != 0)
		captureEvalScope(fc, c);
	if(body != nil)
		genStmts(fc, body);
	if(kind == 2){
		emitop(fc, "get_loc_checkthis");
		emit16(fc, thisidx + fc.nparam);
	}else if(kind == 1)
		emitop(fc, "push_this");
	else
		emitop(fc, "undefined");
	emitop(fc, "return");
	evallow = oldev2;
	if(fc.err != "" && c.err == "")
		c.err = fc.err;
	f := buildfunc(fc, "");
	if(mfn != nil){
		f.ndef = flen;
		if(mfn.src != "")
			f.source = mfn.src;
		if((mfn.iv & F_GEN) != 0)
			f.flags = f.flags | (1 << 4);
		if((mfn.iv & F_ASYNC) != 0)
			f.flags = f.flags | (1 << 5);
	}else{
		f.ndef = 0;
	}
	f.flags = f.flags | EV_NEWTARGET | EV_SUPERPROP;
	if(kind == 2)
		f.flags = f.flags | EV_SUPERCALL;
	if(kind == 0 || kind == 2){
		capv: JsRead->V;
		capv.tag = JsRead->VINT;
		capv.b = EV_SUPERPROP;
		if(kind == 2)
			capv.b = EV_SUPERPROP | EV_SUPERCALL;
		if(kind == 2){
			bbv: JsRead->V;
			bbv.tag = JsRead->VBOOL;
			bbv.b = 1;
			f.props = array[2] of JsRead->Prop;
			f.props[0] = JsRead->Prop("@@caps", capv, 0);
			f.props[1] = JsRead->Prop("@@derived", bbv, 0);
			f.nprop = 2;
		}else{
			f.props = array[1] of JsRead->Prop;
			f.props[0] = JsRead->Prop("@@caps", capv, 0);
			f.nprop = 1;
		}
	}
	fv: JsRead->V;
	fv.tag = JsRead->VFUNC;
	fv.f = f;
	return fv;
}

# instance or static initializer function for fields and static blocks
genFieldsFunc(c: ref CC, els: array of ref Node, isstatic: int,
              needbrand: int, keynames: array of string): JsRead->V
{
	oldev3 := evallow;
	evallow = EV_NEWTARGET | EV_SUPERPROP;
	fc := ccnew(c);
	fc.strict = 1;
	fc.direct = c.direct;
	captureWiths(fc, c);
	forcePrivCaptures(fc, c);
	sbnpb := array[len els] of int;
	for(evi := 0; evi < len els; evi++){
		ev := els[evi];
		if(ev == nil)
			continue;
		if(isstatic != 0 && (ev.iv & CE_SBLOCK) != 0 &&
		   ev.a != nil){
			oldnp := fc.npb;
			renameParamBodyVars(fc, ev.a);
			collectDecls(fc, ev.a);
			sbnpb[evi] = fc.npb - oldnp;
		}
		if(scanDirectEval(ev.a) != 0 ||
		   scanDirectEval(ev.b) != 0)
			fc.evaldyn = 1;
	}
	h := addvar(fc, " <home>");
	emitop(fc, "special_object");
	emitb(fc, 4);
	putloc(fc, h);
	tix := addvar(fc, "this");
	emitop(fc, "push_this");
	putloc(fc, tix);
	ntf := addvar(fc, " <newtarget>");
	emitop(fc, "undefined");
	putloc(fc, ntf);
	if(fc.evaldyn != 0)
		captureEvalScope(fc, c);
	pbcursor := 0;
	if(isstatic == 0 && needbrand != 0){
		emitop(fc, "push_this");
		getloc(fc, h);
		emitop(fc, "add_brand");
	}
	for(i := 0; i < len els; i++){
		e := els[i];
		estatic := (e.iv & CE_STATIC) != 0;
		if(estatic != isstatic)
			continue;
		if((e.iv & CE_SBLOCK) != 0){
			if(isstatic != 0){
				nb_sb := 0;
				if(i < len sbnpb)
					nb_sb = sbnpb[i];
				sbstart := pbcursor;
				pbcursor += nb_sb;
				for(pbi := sbstart; pbi < sbstart + nb_sb;
				    pbi++)
					pushAlias(fc, fc.pborig[pbi],
						fc.pbhidden[pbi]);
				pushBlockAliases(fc, e.a);
				if(e.a != nil && e.a.iv > 0)
					pushLexAliases(fc, e.a.iv - 1);
				genStmts(fc, e.a);
				if(e.a != nil && e.a.iv > 0)
					popLexAliases(fc, e.a.iv - 1);
				popBlockAliases(fc, e.a);
				for(pbd := 0; pbd < nb_sb; pbd++)
					popAlias(fc);
			}
			continue;
		}
		if((e.iv & CE_FIELD) == 0)
			continue;
		init: ref Node;
		init = e.b;
		emitop(fc, "push_this");
		if((e.iv & CE_PRIVATE) != 0){
			loadName(fc, e.s);
			if(init != nil){
				genExpr(fc, init);
				infername(fc, init, e.s);
			}else
				emitop(fc, "undefined");
			emitop(fc, "define_private_field");
		}else if((e.iv & CE_COMPUTED) != 0){
			if(i < len keynames && keynames[i] != "")
				loadName(fc, keynames[i]);
			else
				genExpr(fc, e.a);
			if(init != nil){
				genExpr(fc, init);
				if(isAnonExpr(init) != 0)
					emitop(fc, "set_name_computed");
			}else
				emitop(fc, "undefined");
			emitop(fc, "define_array_el");
			emitop(fc, "drop");
			emitop(fc, "drop");
		}else{
			if(init != nil){
				genExpr(fc, init);
				infername(fc, init, e.s);
			}else
				emitop(fc, "undefined");
			emitopatom(fc, "define_field", atomid(rc, e.s));
		}
	}
	evallow = oldev3;
	if(fc.err != "" && c.err == "")
		c.err = fc.err;
	emitop(fc, "undefined");
	emitop(fc, "return");
	f := buildfunc(fc, "");
	f.flags = f.flags | EV_NEWTARGET;
	capv: JsRead->V;
	capv.tag = JsRead->VINT;
	capv.b = EV_SUPERPROP | EV_NEWTARGET;
	f.props = array[1] of JsRead->Prop;
	f.props[0] = JsRead->Prop("@@caps", capv, 0);
	f.nprop = 1;
	fv: JsRead->V;
	fv.tag = JsRead->VFUNC;
	fv.f = f;
	return fv;
}

pushfunc(c: ref CC, fv: JsRead->V)
{
	cp := addcp(c, fv);
	emitop(c, "fclosure");
	emit32(c, cp);
}

genClass(c: ref CC, n: ref Node)
{
	oldcs := c.strict;
	c.strict = 1;
	derived := n.a != nil;
	cname := n.s;
	if(cname == "" && pendingclassname != ""){
		cname = pendingclassname;
		pendingclassname = "";
	}
	haspriv := 0;
	hasipriv := 0;
	hasstaticpriv := 0;
	hasifield := 0;
	hasstatic := 0;
	oldnp0 := c.np;
	ctoridx := -1;
	for(i := 0; i < n.n; i++){
		e := n.kids[i];
		if((e.iv & CE_PRIVATE) != 0){
			haspriv = 1;
			if((e.iv & CE_STATIC) != 0)
				hasstaticpriv = 1;
			else
				hasipriv = 1;
		}
		if((e.iv & CE_STATIC) != 0)
			hasstatic = 1;
		if((e.iv & CE_FIELD) != 0 && (e.iv & CE_STATIC) == 0)
			hasifield = 1;
		if((e.iv & CE_PRIVATE) != 0 &&
		   (e.iv & CE_STATIC) == 0)
			hasifield = 1;
		if((e.iv & CE_SBLOCK) != 0)
			hasstatic = 1;
		if(ctoridx < 0 && (e.iv & CE_FIELD) == 0 &&
		   (e.iv & (CE_STATIC | CE_KINDMASK | CE_COMPUTED)) == 0 &&
		   e.s == "constructor")
			ctoridx = i;
	}
	pslot := array[n.n] of int;
	sslot := array[n.n] of int;
	keynames := array[n.n] of string;
	for(pi0 := 0; pi0 < n.n; pi0++){
		pslot[pi0] = -1;
		sslot[pi0] = -1;
		keynames[pi0] = "";
	}
	nalias0 := 0;
	classslot := -1;
	ctorval := -1;
	if(n.s != ""){
		classslot = newtemp(c);
		ctorval = newtemp(c);
		emitopatom(c, "get_var", atomid(rc, "__tdz"));
		putloc(c, classslot);
		pushAlias(c, n.s, c.vars[classslot]);
		nalias0++;
		marklex(c, c.vars[classslot]);
		markconst(c, c.vars[classslot]);
	}
	# heritage, saved in a local for super()
	if(derived){
		oldcse := c.strict;
		c.strict = 1;
		genExpr(c, n.a);
		c.strict = oldcse;
		pv := newtemp(c);
		emitop(c, "dup");
		putloc(c, pv);
		pushAlias(c, " <super>", c.vars[pv]);
		nalias0++;
	}else
		emitop(c, "undefined");
	# private names are locals shared by every method of the class
	for(i = 0; i < n.n; i++){
		e := n.kids[i];
		if((e.iv & CE_PRIVATE) == 0)
			continue;
		pk := 1;
		if((e.iv & CE_FIELD) == 0 && (e.iv & CE_SBLOCK) == 0){
			k := (e.iv & CE_KINDMASK) >> 1;
			if(k == 0)
				pk = 2;
			else if(k == 1)
				pk = 4;
			else
				pk = 8;
		}
		if(pk == 1){
			emitopatom(c, "private_symbol",
				atomid(rc, e.s));
			vi := newtemp(c);
			putloc(c, vi);
			pslot[i] = vi;
			pushAlias(c, e.s, c.vars[vi]);
			nalias0++;
		}else{
			vp := newtemp(c);
			sp := newtemp(c);
			pslot[i] = vp;
			sslot[i] = sp;
			pushAlias(c, e.s, c.vars[vp]);
			nalias0++;
			pushAlias(c, e.s + privsuffix(e.iv),
				c.vars[sp]);
			nalias0++;
		}
		addpname(c, e.s, pk);
	}
	fivar := -1;
	if(hasifield != 0){
		fivar = newtemp(c);
		pushAlias(c, " <fields>", c.vars[fivar]);
		nalias0++;
	}
	# constructor
	ctorfn: ref Node;
	ctorfn = nil;
	if(ctoridx >= 0)
		ctorfn = n.kids[ctoridx].b;
	ckind := 1;
	if(derived)
		ckind = 2;
	cv := genClassFunc(c, ctorfn, ckind, fivar);
	if(n.src != "" && cv.tag == JsRead->VFUNC)
		cv.f.source = n.src;
	pushfunc(c, cv);
	emitopatom(c, "define_class", atomid(rc, cname));
	if(derived)
		emitb(c, 1);
	else
		emitb(c, 0);
	# stack: ctor proto
	if(classslot >= 0){
		emitop(c, "swap");
		emitop(c, "dup");
		putloc(c, ctorval);
		emitop(c, "swap");
	}
	for(kfi := 0; kfi < n.n; kfi++){
		ke := n.kids[kfi];
		if(ke == nil || (ke.iv & CE_FIELD) == 0 ||
		   (ke.iv & CE_COMPUTED) == 0)
			continue;
		genExpr(c, ke.a);
		emitop(c, "to_propkey");
		kfs := newtemp(c);
		putloc(c, kfs);
		keynames[kfi] = c.vars[kfs];
	}
	if(hasipriv != 0){
		emitop(c, "dup");
		emitop(c, "null");
		emitop(c, "swap");
		emitop(c, "add_brand");
	}
	# instance elements
	for(i = 0; i < n.n; i++){
		e := n.kids[i];
		if(i == ctoridx)
			continue;
		if((e.iv & CE_STATIC) != 0)
			continue;
		if((e.iv & CE_FIELD) != 0 || (e.iv & CE_SBLOCK) != 0)
			continue;
		if((e.iv & CE_PRIVATE) != 0){
			mv := genClassFunc(c, e.b, 0, -1);
			pushfunc(c, mv);
			emitop(c, "set_home_object");
			nmfun := e.s;
			kf := (e.iv & CE_KINDMASK) >> 1;
			if(kf == 1)
				nmfun = "get " + e.s;
			else if(kf == 2)
				nmfun = "set " + e.s;
			emitopatom(c, "set_name", atomid(rc, nmfun));
			emitop(c, "dup");
			putloc(c, sslot[i]);
			putloc(c, pslot[i]);
			continue;
		}
		mv := genClassFunc(c, e.b, 0, -1);
		if((e.iv & CE_COMPUTED) != 0){
			genExpr(c, e.a);
			emitop(c, "to_propkey");
			pushfunc(c, mv);
			emitop(c, "define_method_computed");
			emitb(c, (e.iv & CE_KINDMASK) >> 1);
		}else{
			pushfunc(c, mv);
			emitopatom(c, "define_method", atomid(rc, e.s));
			emitb(c, (e.iv & CE_KINDMASK) >> 1);
		}
	}
	# instance field initializer
	if(fivar >= 0){
		fv := genFieldsFunc(c, n.kids, 0, hasipriv, keynames);
		pushfunc(c, fv);
		emitop(c, "set_home_object");
		putloc(c, fivar);
	}
	# static side
	if(hasstatic != 0){
		emitop(c, "swap");
		if(hasstaticpriv != 0){
			emitop(c, "dup");
			emitop(c, "dup");
			emitop(c, "add_brand");
		}
		for(i = 0; i < n.n; i++){
			e := n.kids[i];
			if((e.iv & CE_STATIC) == 0)
				continue;
			if((e.iv & CE_FIELD) != 0 || (e.iv & CE_SBLOCK) != 0)
				continue;
			if((e.iv & CE_PRIVATE) != 0){
				mv := genClassFunc(c, e.b, 0, -1);
				pushfunc(c, mv);
				emitop(c, "set_home_object");
				nmfun := e.s;
				kf := (e.iv & CE_KINDMASK) >> 1;
				if(kf == 1)
					nmfun = "get " + e.s;
				else if(kf == 2)
					nmfun = "set " + e.s;
				emitopatom(c, "set_name",
					atomid(rc, nmfun));
				emitop(c, "dup");
				putloc(c, sslot[i]);
				putloc(c, pslot[i]);
				continue;
			}
			mv := genClassFunc(c, e.b, 0, -1);
			if((e.iv & CE_COMPUTED) != 0){
				genExpr(c, e.a);
				emitop(c, "to_propkey");
				pushfunc(c, mv);
				emitop(c, "define_method_computed");
				emitb(c, (e.iv & CE_KINDMASK) >> 1);
			}else{
				pushfunc(c, mv);
				emitopatom(c, "define_method", atomid(rc, e.s));
				emitb(c, (e.iv & CE_KINDMASK) >> 1);
			}
		}
		# static fields and blocks run with the constructor as this
		if(classslot >= 0){
			getloc(c, ctorval);
			putloc(c, classslot);
		}
		sf := genFieldsFunc(c, n.kids, 1, 0, keynames);
		emitop(c, "dup");
		pushfunc(c, sf);
		emitop(c, "set_home_object");
		emitop(c, "call_method");
		emit16(c, 0);
		emitop(c, "drop");
		emitop(c, "swap");
	}else if(classslot >= 0){
		getloc(c, ctorval);
		putloc(c, classslot);
	}
	emitop(c, "drop");
	for(pai := 0; pai < nalias0; pai++)
		popAlias(c);
	c.np = oldnp0;
	c.strict = oldcs;
}

# ---------------- module code generation ----------------

genModuleLink(c: ref CC, prog: ref Node)
{
	for(i := 0; i < prog.n; i++){
		st := prog.kids[i];
		if(st == nil)
			continue;
		if(st.k == NK_FUNCDECL){
			gen(c, st);
			continue;
		}
		if(st.k != NK_EXPORT)
			continue;
		if(st.iv == 0 && st.a != nil &&
		   st.a.k == NK_FUNCDECL){
			gen(c, st.a);
		}else if(st.iv == 5 && st.a != nil &&
		   st.a.k == NK_FUNCDECL){
			if(st.a.s != ""){
				gen(c, st.a);
			}else{
				fv := genFunc(c, st.a.a);
				pushfunc(c, fv);
				emitopatom(c, "set_name",
					atomid(rc, "default"));
				storeNameInit(c, "*default*", 0);
			}
		}
	}
}

genModuleEval(c: ref CC, prog: ref Node)
{
	for(i := 0; i < prog.n && c.err == ""; i++){
		st := prog.kids[i];
		if(st == nil)
			continue;
		if(st.k == NK_IMPORT || st.k == NK_FUNCDECL)
			continue;
		if(st.k == NK_EXPORT){
			if(st.iv == 0){
				if(st.a != nil &&
				   st.a.k != NK_FUNCDECL)
					gen(c, st.a);
			}else if(st.iv == 5){
				a := st.a;
				if(a == nil)
					continue;
				if(a.k == NK_FUNCDECL)
					continue;
				if(a.k == NK_CLASS){
					genExpr(c, a);
					nm := a.s;
					if(nm == "" || nm == "default")
						storeNameInit(c, "*default*", 0);
					else
						storeNameInit(c, nm, 0);
				}else{
					genExpr(c, a);
					infername(c, a, "default");
					storeNameInit(c, "*default*", 0);
				}
			}
			continue;
		}
		gen(c, st);
	}
}

compilemodule(r: ref JsRead->R, src: string,
              name: string): (ref JsRead->Mod, string)
{
	if(meta == nil){
		e := init();
		if(e != "")
			return (nil, e);
	}
	compgenctr++;
	compilegen = -compgenctr;
	rc = r;
	noarguments = 0;
	staticdepth = 0;
	lexmodule = 1;
	e := lex(src);
	lexmodule = 0;
	if(e != "")
		return (nil, e);
	tp = 0;
	perr = "";
	evallow = 0;
	usingok = 0;
	evalinit = 0;
	has_evalactive = 0;
	has_evalhome = 0;
	has_evalsuper = 0;
	evalprivs = nil;
	nevalpriv = 0;
	ncatch = 0;
	catchOrig = nil;
	catchHidden = nil;
	catchStart = nil;
	catchN = nil;
	blkOrig = nil;
	blkHidden = nil;
	blkStart = nil;
	blkN = nil;
	nbfn = 0;
	annexnames = nil;
	topnames = nil;
	classdepth = 0;
	classderive = 0;
	inparams = 0;
	noyield = 0;
	noin = 0;
	asyncparse = 1;
	genparse = 0;
	moduleparse = 1;
	prog := parseModuleProgram();
	moduleparse = 0;
	if(perr != "")
		return (nil, perr);
	if(hasTopReturn(prog) != 0)
		return (nil, "SyntaxError: return not in function");
	verr := checkNode(prog, 1);
	if(verr != "")
		return (nil, verr);
	verr = checkLabels(prog, nil);
	if(verr != "")
		return (nil, verr);
	prog = unwrapLabels(prog);
	verr = checkPrivs(prog, nil, 0);
	if(verr != "")
		return (nil, verr);
	c := ccnew(nil);
	c.strict = 1;
	c.direct = 0;
	c.iseval = 0;
	c.ismodule = 1;
	c.allowargs = 0;
	blockRename(prog);
	m := ref JsRead->Mod;
	m.name = name;
	m.reqs = array[0] of JsRead->Prop;
	m.exports = array[0] of JsRead->Export;
	m.imports = array[0] of JsRead->Import;
	m.stars = array[0] of int;
	m.nexport = 0;
	m.nstar = 0;
	m.nimport = 0;
	m.tla = 0;
	m.func = nil;
	m.env = nil;
	modout = m;
	me := modulePrepare(c, prog, m);
	if(me != "")
		return (nil, me);
	collectDecls(c, prog);
	thisidx0 := addvar(c, "this");
	emitop(c, "push_this");
	putloc(c, thisidx0);
	for(i := 0; i < c.nlex; i++){
		emitopatom(c, "get_var", atomid(rc, "__tdz"));
		putloc(c, addvar(c, c.lexnames[i]));
	}
	emitop(c, "push_this");
	jf := emitjump(c, "if_false");
	genModuleLink(c, prog);
	emitop(c, "return_undef");
	patch(c, jf);
	genModuleEval(c, prog);
	if(c.err != "")
		return (nil, c.err);
	emitop(c, "undefined");
	emitop(c, "return_async");
	f := buildfunc(c, "<eval>");
	f.jsmode = 1;
	f.flags = f.flags | (1 << 5);
	f.source = src;
	f.filename = name;
	m.func = f;
	return (m, "");
}

# ---------------- public entry ----------------

init(): string
{
	sys = load Sys Sys->PATH;
	meta = load JsMeta JsMeta->PATH;
	if(meta == nil)
		return "cannot load jsmeta";
	meta->init();
	return "";
}

compile(r: ref JsRead->R, src: string, mode: int,
        parent: ref JsRead->Func): (ref JsRead->Func, string)
{
	if(meta == nil){
		e := init();
		if(e != "")
			return (nil, e);
	}
	compgenctr++;
	compilegen = -compgenctr;
	rc = r;
	noarguments = 0;
	staticdepth = 0;
	lexmodule = 0;
	e := lex(src);
	if(e != "")
		return (nil, e);
	tp = 0;
	perr = "";
	evallow = 0;
	usingok = 0;
	evalinit = 0;
	has_evalactive = 0;
	has_evalhome = 0;
	has_evalsuper = 0;
	evalprivs = nil;
	nevalpriv = 0;
	if(mode == 1 && parent != nil){
		for(ci := 0; ci < len parent.closures; ci++){
			cn := parent.closures[ci].name;
			if(len cn <= 1 || cn[0] != '#')
				continue;
			okp := 1;
			for(cj := 0; cj < len cn; cj++)
				if(cn[cj] == ' ')
					okp = 0;
			if(okp != 0 && evalprivhas(cn) == 0){
				na := array[nevalpriv + 1] of string;
				for(pi := 0; pi < nevalpriv; pi++)
					na[pi] = evalprivs[pi];
				na[nevalpriv] = cn;
				evalprivs = na;
				nevalpriv++;
			}
		}
	}
	if(mode == 1 && parent != nil){
		evallow = parent.flags &
			(EV_NEWTARGET | EV_SUPERCALL |
			 EV_SUPERPROP | EV_ARGUMENTS);
		if((parent.flags & EV_ARGUMENTS) == 0)
			evalinit = 1;
		for(ci2 := 0; ci2 < len parent.closures; ci2++)
			if(parent.closures[ci2].name == "this.active_func")
				has_evalactive = 1;
		for(pi := 0; pi < len parent.props; pi++){
			if(parent.props[pi].name == "@@home"){
				evalhomev = parent.props[pi].val;
				has_evalhome = 1;
			}else if(parent.props[pi].name == "@@super"){
				evalsuperv = parent.props[pi].val;
				has_evalsuper = 1;
			}else if(parent.props[pi].name == "@@caps" &&
			   parent.props[pi].val.tag == JsRead->VINT){
				evallow = evallow |
					parent.props[pi].val.b;
			}
		}
	}
	prog := parseProgram();
	if(perr != "")
		return (nil, perr);
	# direct eval inside a function with a non-simple parameter list may not
	# introduce a var/lexical binding that collides with a parameter name
	# (including the implicit arguments binding).
	if(mode == 1 && parent != nil && parent.ndef < parent.nargs){
		names: array of string;
		nn := 0;
		(names, nn) = collectNames(names, nn, prog);
		isarrow := 0;
		if((parent.flags & (1 << 6)) == 0)
			isarrow = 1;
		for(i := 0; i < nn; i++){
			bad := 0;
			if(names[i] == "arguments" && isarrow == 0)
				bad = 1;
			for(j := 0; j < parent.nargs && j < len parent.locals; j++)
				if(parent.locals[j].name == names[i])
					bad = 1;
			if(bad != 0)
				return (nil, "SyntaxError: redeclaration of " + names[i]);
		}
	}
	st := 0;
	for(pi9 := 0; pi9 < prog.n; pi9++){
		s9 := prog.kids[pi9];
		if(s9 == nil || s9.k != NK_STR)
			break;
		if(isUseStrictNode(s9))
			st = 1;
	}
	# a direct eval is strict when the calling code is strict
	if(mode == 1 && parent != nil && (parent.jsmode & 1) != 0)
		st = 1;
	if(mode == 1 && parent != nil && st == 0 &&
	   parent.ndef >= parent.nargs){
		names: array of string;
		nn := 0;
		(names, nn) = collectVarNames(names, nn, prog);
		for(i := 0; i < nn; i++)
			for(j := 0; j < len parent.locals; j++)
				if(parent.locals[j].name == names[i] &&
				   (parent.locals[j].flags & 16r20) != 0)
					return (nil,
						"SyntaxError: redeclaration of " +
						names[i]);
	}
	if(hasTopReturn(prog) != 0)
		return (nil, "SyntaxError: return not in function");
	verr := checkNode(prog, st);
	if(verr != "")
		return (nil, verr);
	verr = checkLabels(prog, nil);
	if(verr != "")
		return (nil, verr);
	prog = unwrapLabels(prog);
	verr = checkPrivs(prog, nil, 0);
	if(verr != "")
		return (nil, verr);
	c := ccnew(nil);
	c.strict = st;
	c.direct = 0;
	if(mode == 1)
		c.direct = 1;
	if(mode == 2)
		c.scripteval = 1;
	c.iseval = 1;
	if((evallow & EV_ARGUMENTS) != 0)
		c.allowargs = 1;
	if(st == 0){
		forceRename = 1;
		annexPrepare(prog, nil);
		annexPrepareFunc(prog, 0);
		forceRename = 0;
	}
	if(c.scripteval != 0)
		scriptMark(prog);
	blockRename(prog);
	collectDecls(c, prog);
	if(c.scripteval != 0)
		emitScriptPrelude(c, prog);
	if(st == 0){
		# global function bindings are all-or-nothing: fail before
		# defining any of them if one is not configurable
		for(gi := 0; gi < prog.n; gi++){
			gk := prog.kids[gi];
			if(gk == nil || gk.k != NK_FUNCDECL)
				continue;
			emitopatom(c, "get_var", atomid(rc, "__gfnchk"));
			pushstr(c, gk.s);
			emitop(c, "call1");
			emitop(c, "drop");
		}
	}
	if(st == 0 || c.scripteval != 0){
		for(vi := 0; vi < c.nvar; vi++){
			vn := c.vars[vi];
			if(islex(c, vn) || genhidden(vn) != 0 ||
			   vn == "this")
				continue;
			emitopatom(c, "get_var",
				atomid(rc, "__dynvar"));
			pushstr(c, vn);
			emitop(c, "call1");
			emitop(c, "drop");
		}
	}
	thisidx0 := addvar(c, "this");
	emitop(c, "push_this");
	putloc(c, thisidx0);
	ntidx0 := addvar(c, " <newtarget>");
	emitop(c, "special_object");
	emitb(c, 3);
	putloc(c, ntidx0);
	# Annex B: block-level function declarations create a var binding in
	# the surrounding variable environment, initialized to undefined
	for(ai := 0; ai < len annexnames; ai++){
		emitopatom(c, "get_var", atomid(rc, "__dynvar"));
		pushstr(c, annexnames[ai]);
		emitop(c, "call1");
		emitop(c, "drop");
	}
	for(i := 0; i < c.nlex; i++){
		emitopatom(c, "get_var", atomid(rc, "__tdz"));
		putloc(c, addvar(c, c.lexnames[i]));
	}
	# eval completion value lives in a scratch local
	retv := addvar(c, " <ret>");
	c.retloc = retv;
	genBody(c, prog);
	if(c.err != "")
		return (nil, c.err);
	getloc(c, retv);
	emitop(c, "return");
	f := buildfunc(c, "<eval>");
	f.jsmode = st | ((mode & 1) << 1);
	f.flags = f.flags | (evallow &
		(EV_NEWTARGET | EV_SUPERCALL |
		 EV_SUPERPROP | EV_ARGUMENTS));
	if(has_evalsuper != 0 || has_evalhome != 0){
		np := 0;
		if(has_evalsuper != 0)
			np = 1;
		if(has_evalhome != 0)
			np++;
		f.props = array[np] of JsRead->Prop;
		np = 0;
		if(has_evalsuper != 0)
			f.props[np++] = JsRead->Prop("@@super", evalsuperv, 0);
		if(has_evalhome != 0)
			f.props[np++] = JsRead->Prop("@@home", evalhomev, 0);
		f.nprop = np;
	}
	return (f, "");
}
