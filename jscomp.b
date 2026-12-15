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
rc: ref JsRead->R;

# ---------------- tokens ----------------

TK_EOF, TK_ID, TK_NUM, TK_STR, TK_PUNC, TK_BIG, TK_REG, TK_TMPL: con iota;

Tok: adt {
	k:	int;
	s:	string;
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
NK_SPREAD, NK_AWAIT, NK_YIELD, NK_TMPL: con iota;

Node: adt {
	k:	int;
	s:	string;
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
};

F_GEN: con 16r1000;
F_ASYNC: con 16r2000;
F_METHOD: con 16r4000;
F_NAMEDEXPR: con 16r8000;

OF_COMPUTED: con 1;
OF_METHOD: con 2;
OF_GET: con 4;
OF_SET: con 8;
OF_KINDMASK: con 12;
OF_COLON: con 16;

mknode(k: int): ref Node
{
	n := ref Node;
	n.k = k;
	return n;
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
# capabilities inherited by eval code: 0x40 new.target, 0x80 super(),
# 0x100 super.prop, 0x200 arguments
evallow: int;
evalinit: int;
has_evalactive: int;
forceRename: int;
annexnames: array of string;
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

evalprivhas(name: string): int
{
	for(i := 0; i < nevalpriv; i++)
		if(evalprivs[i] == name)
			return 1;
	return 0;
}

isalpha(c: int): int
{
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
	if(isalpha(c) || isdigit(c) || c == 16rB7 || c == 16r387 ||
	   (c >= 16r1369 && c <= 16r1371) || c == 16r19DA ||
	   c == 16r200C || c == 16r200D)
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
	c.iv[j] = iv;
	c.nl[j] = byte nl;
	c.esc[j] = byte 0;
	c.p0[j] = lexp0;
	c.p1[j] = lexp1;
	ntok++;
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

scantmpl(src: string, st: int): (string, int, int, string)
{
	n := len src;
	i := st;
	out := "";
	while(i < n){
		ch := src[i];
		if(ch == '`'){
			i++;
			return (out, 0, i, "");
		}
		if(ch == '$' && i + 1 < n && src[i+1] == '{'){
			i += 2;
			return (out, 1, i, "");
		}
		if(ch == '\\' && i + 1 < n){
			i++;
			e := src[i];
			if(e == 'n') out += "\n";
			else if(e == 't') out += "\t";
			else if(e == 'r') out += "\r";
			else if(e == 'b') out += "\b";
			else if(e == 'f') out += "\f";
			else if(e == 'v') out += "\v";
			else if(e == '0') out += "\0";
			else if(e == '\n') { }
			else if(e == '\r'){
				if(i + 1 < n && src[i+1] == '\n')
					i++;
			}else if(e == 'x'){
				h1 := 0;
				h2 := 0;
				if(i + 2 < n){
					h1 = hexval(src[i+1]);
					h2 = hexval(src[i+2]);
				}
				if(h1 >= 0 && h2 >= 0){
					out += sys->sprint("%c", h1 * 16 + h2);
					i += 2;
				}
			}else if(e == 'u'){
				h := 0;
				k := 1;
				ok := 0;
				if(i + 1 < n && src[i+1] == '{'){
					k = 2;
					while(i + k < n && src[i+k] != '}'){
						hv := hexval(src[i+k]);
						if(hv < 0)
							break;
						if(h > (16r10FFFF - hv) / 16)
							return ("", 0, i, "SyntaxError: invalid Unicode escape sequence");
						h = h * 16 + hv;
						k++;
						ok = 1;
					}
					if(ok && i + k < n && src[i+k] == '}'){
						out += sys->sprint("%c", h);
						i += k;
					}else
						return ("", 0, i, "SyntaxError: invalid Unicode escape sequence");
				}else{
					ok = 1;
					for(j := 0; j < 4; j++){
						hv := 0;
						if(i + 1 + j < n)
							hv = hexval(src[i+1+j]);
						if(hv < 0){
							ok = 0;
							break;
						}
						h = h * 16 + hv;
					}
					if(ok){
						out += sys->sprint("%c", h);
						i += 4;
					}
				}
			}else
				out += src[i:i+1];
			i++;
			continue;
		}
		out += src[i:i+1];
		i++;
	}
	return ("", 0, i, "SyntaxError: unterminated template literal");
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

regexallowed(nl: int): int
{
	if(ntok == 0)
		return 1;
	lt := tokget(ntok - 1);
	if(lt.k == TK_ID){
		if(lt.s == "break" || lt.s == "continue")
			return nl;
		if(lt.s == "return" || lt.s == "throw" || lt.s == "case" ||
		   lt.s == "delete" || lt.s == "void" || lt.s == "typeof" ||
		   lt.s == "new" || lt.s == "in" || lt.s == "instanceof" ||
		   lt.s == "yield" || lt.s == "else" ||
		   lt.s == "do")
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

lex(src: string): string
{
	tokchunks = nil;
	toknch = 0;
	tokstrs = nil;
	toknstr = 0;
	tokstrcap = 0;
	ntok = 0;
	pl := array[] of {
		">>>=", "===", "!==", "**=", "<<=", ">>=", "&&=", "||=", "??=",
		"...", ">>>", "=>", "==", "!=", "<=", ">=", "&&", "||", "??",
		"++", "--", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=",
		"**", "<<", ">>", "?.",
		"{", "}", "(", ")", "[", "]", ";", ",", "<", ">", "+", "-",
		"*", "/", "%", "&", "|", "^", "!", "~", "?", ":", "=", ".", "#"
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
		if(c == '<' && haspre(i, "<!--")){
			while(i < n && src[i] != '\n' && src[i] != '\r' &&
			      src[i] != 16r2028 && src[i] != 16r2029)
				i++;
			continue;
		}
		if(c == '-' && bol != 0 && haspre(i, "-->")){
			while(i < n && src[i] != '\n' && src[i] != '\r' &&
			      src[i] != 16r2028 && src[i] != 16r2029)
				i++;
			continue;
		}
		bol = 0;
		if(c == '/' && haspre(i, "//")){
			while(i < n && src[i] != '\n' && src[i] != '\r' &&
			      src[i] != 16r2028 && src[i] != 16r2029)
				i++;
			continue;
		}
		if(c == '/' && haspre(i, "/*")){
			i += 2;
			while(i + 1 < n && !(src[i] == '*' && src[i+1] == '/')){
				if(src[i] == '\n')
					nl = 1;
				i++;
			}
			i += 2;
			continue;
		}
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
				puttokp(33, piv, nl);
			}else{
				if(nbt > 0){
					nbt--;
					piv = bt[nbt];
				}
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
				if((fl & bit) != 0)
					return "SyntaxError: duplicate regexp flag";
				fl = fl | bit;
				i++;
			}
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
					name += sys->sprint("%c", h);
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
			ishex := 0;
			nhex := 0;
			nbin := 0;
			noct := 0;
			if(c == '0' && i + 1 < n && (src[i+1] == 'x' || src[i+1] == 'X')){
				ishex = 1;
				i += 2;
				while(i < n && hexval(src[i]) >= 0){
					i++;
					nhex++;
				}
				if(nhex == 0 || (i < n &&
				   (isalnum(src[i]) || src[i] == '_')))
					return "SyntaxError: invalid number";
			}else if(c == '0' && i + 1 < n && (src[i+1] == 'b' || src[i+1] == 'B')){
				i += 2;
				while(i < n && (src[i] == '0' || src[i] == '1')){
					i++;
					nbin++;
				}
				if(nbin == 0 || (i < n &&
				   (isalnum(src[i]) || src[i] == '_')))
					return "SyntaxError: invalid number";
			}else if(c == '0' && i + 1 < n && (src[i+1] == 'o' || src[i+1] == 'O')){
				i += 2;
				while(i < n && src[i] >= '0' && src[i] <= '7'){
					i++;
					noct++;
				}
				if(noct == 0 || (i < n &&
				   (isalnum(src[i]) || src[i] == '_')))
					return "SyntaxError: invalid number";
			}else{
				while(i < n && isdigit(src[i]))
					i++;
				if(i < n && src[i] == '.'){
					i++;
					while(i < n && isdigit(src[i]))
						i++;
				}
				if(i < n && (src[i] == 'e' || src[i] == 'E')){
					i++;
					if(i < n && (src[i] == '+' || src[i] == '-'))
						i++;
					while(i < n && isdigit(src[i]))
						i++;
				}
			}
			txt := src[st:i];
			if(i < n && src[i] == 'n'){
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
			(iv, rv) := numvaltxt(txt, ishex);
			lexp1 = i;
			puttok(TK_NUM, txt, iv, rv, nl);
			nl = 0;
			continue;
		}
		if(c == '"' || c == '\''){
			q := c;
			i++;
			out := "";
			octf := 0;
			while(i < n && src[i] != q){
				ch := src[i];
				if(ch == '\n' || ch == '\r')
					return "SyntaxError: unterminated string literal";
				if(ch == '\\' && i + 1 < n){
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
						out += sys->sprint("%c", oc);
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
						out += sys->sprint("%c", ov1);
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
						out += sys->sprint("%c", h1 * 16 + h2);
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
							out += sys->sprint("%c", h);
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
							out += sys->sprint("%c", h);
							i += 4;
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
			puttok(TK_STR, out, octf, 0.0, nl);
			nl = 0;
			continue;
		}
		if(c == '`'){
			(tout, tknd, tni, terr) := scantmpl(src, i + 1);
			if(terr != "")
				return terr;
			i = tni;
			lexp1 = i;
			puttok(TK_TMPL, tout, tknd, 0.0, nl);
			nl = 0;
			if(tknd != 0)
				pushtmpl();
			continue;
		}
		if(c == '}' && ntmpl > 0 && tmplBr[ntmpl-1] == 0){
			i++;
			ntmpl--;
			(tout, tknd, tni, terr) := scantmpl(src, i);
			if(terr != "")
				return terr;
			i = tni;
			lexp1 = i;
			puttok(TK_TMPL, tout, 2 + tknd, 0.0, nl);
			nl = 0;
			if(tknd != 0)
				pushtmpl();
			continue;
		}
		# punctuators, longest first
		got := 0;
		for(pi := 0; pi < len pl; pi++){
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
				}else if(pl[pi] == "}"){
					if(nbt > 0){
						nbt--;
						piv = bt[nbt];
					}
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
	i := 0;
	if(ishex){
		v := 0;
		for(i = 2; i < len txt; i++){
			h := hexval(txt[i]);
			if(h < 0) break;
			v = v * 16 + h;
		}
		return (v, real v);
	}
	if(len txt > 1 && txt[0] == '0' && (txt[1] == 'b' || txt[1] == 'B')){
		v := 0;
		for(i = 2; i < len txt; i++)
			v = v * 2 + (txt[i] - '0');
		return (v, real v);
	}
	if(len txt > 1 && txt[0] == '0' && (txt[1] == 'o' || txt[1] == 'O')){
		v := 0;
		for(i = 2; i < len txt; i++)
			v = v * 8 + (txt[i] - '0');
		return (v, real v);
	}
	ip := 0;
	for(; i < len txt && isdigit(txt[i]); i++)
		ip = ip * 10 + (txt[i] - '0');
	fr := 0.0;
	scale := 1.0;
	if(i < len txt && txt[i] == '.'){
		i++;
		for(; i < len txt && isdigit(txt[i]); i++){
			scale = scale / 10.0;
			fr = fr + real (txt[i] - '0') * scale;
		}
	}
	exp := 0;
	if(i < len txt && (txt[i] == 'e' || txt[i] == 'E')){
		i++;
		esign := 1;
		if(i < len txt && (txt[i] == '+' || txt[i] == '-')){ if(txt[i] == '-') esign = -1; i++; }
		for(; i < len txt && isdigit(txt[i]); i++)
			exp = exp * 10 + (txt[i] - '0');
		exp = exp * esign;
	}
	rv := real ip + fr;
	if(exp > 0)
		for(jj := 0; jj < exp; jj++) rv = rv * 10.0;
	else if(exp < 0)
		for(jj = 0; jj < -exp; jj++) rv = rv / 10.0;
	iv := ip;
	if(rv != real iv || rv < -2147483648.0 || rv > 2147483647.0)
		iv = 0;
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
	if(len s > 0 && s[0] == '.')
		return "0" + s;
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

parseUsing(): ref Node
{
	tp++;
	n := mknode(NK_VAR);
	n.s = "const";
	n.kids = nil;
	n.n = 0;
	for(;;){
		if(cur().k != TK_ID){
			perr = "SyntaxError: expected identifier";
			return n;
		}
		name := cur().s;
		if(kwd(name) != 0){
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
	if(kwd(lab) != 0)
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

parseStatement(): ref Node
{
	t := cur();
	if(t.k == TK_EOF)
		return nil;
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
		if(usingok != 0 && t.s == "using" && t.esc == 0 &&
		   tp + 1 < ntok && tokkind(tp+1) == TK_ID &&
		   toknlget(tp+1) == 0)
			return parseUsing();
		if(single_stmt != 0 && t.s == "let"){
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
		   (t.s == "let" && tp + 1 < ntok &&
		    (tokkind(tp+1) == TK_ID ||
		     (tokkind(tp+1) == TK_PUNC &&
		      (tokstr(tp+1) == "[" || tokstr(tp+1) == "{")))))
			return parseVar(t.s);
		if(t.s == "function")
			return parseFunctionDecl(0);
		if(t.s == "async" && t.esc == 0 && tp + 1 < ntok &&
		   tokstr(tp+1) == "function" &&
		   tokescget(tp+1) == 0){
			tp++;
			ad := parseFunctionDecl(1);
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
		if(kwd(name))
			perr = "SyntaxError: reserved word as identifier";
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
	name := "";
	if(cur().k == TK_ID){
		name = cur().s;
		if(kwd(name) != 0 || (gen != 0 && name == "yield"))
			perr = "SyntaxError: reserved word as identifier";
		tp++;
	}
	oldevp := evallow;
	evallow = 16r240;
	oldasp := asyncparse;
	oldgen := genparse;
	oldinp := inparams;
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
	evallow = oldevp;
	asyncparse = oldasp;
	genparse = oldgen;
	inparams = oldinp;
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

parseFunctionDecl(asyncf: int): ref Node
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
	name := expectid();
	if(kwd(name))
		perr = "SyntaxError: reserved word as identifier";
	oldevd := evallow;
	evallow = 16r240;
	oldgen2 := genparse;
	oldinp2 := inparams;
	oldasp2d := asyncparse;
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
	evallow = oldevd;
	genparse = oldgen2;
	inparams = oldinp2;
	asyncparse = oldasp2d;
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
				computed = parseAssign();
				expectp("]");
			}else if(cur().k == TK_ID || cur().k == TK_STR ||
			   cur().k == TK_NUM){
				keyk = cur().k;
				if(keyk == TK_NUM)
					key = numkey(cur());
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
	if(name == "await" && asyncparse > 0)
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
	NK_IDENT or NK_MEMBER or NK_INDEX =>
		return 1;
	NK_ASSIGN =>
		if(n.s != "=")
			return 0;
		return toPat(n.a);
	NK_ARRAY =>
		for(i := 0; i < n.n; i++){
			if(n.kids[i] == nil)
				continue;
			if(!toPat(n.kids[i]))
				return 0;
		}
		n.iv = 1;
		return 1;
	NK_OBJECT =>
		for(i := 0; i < n.n; i++){
			p := n.kids[i];
			if(p == nil || p.k != NK_PROP)
				return 0;
			if(p.s == "...")
				return 0;
			if(p.b != nil)
				return 0;
			if(!toPat(p.a))
				return 0;
		}
		n.iv = 1;
		return 1;
	}
	return 0;
}

# create a scratch local for pattern destructuring
newtemp(c: ref CC): int
{
	idx := addvar(c, " <pat" + sys->sprint("%d", c.ntmp) + ">");
	c.ntmp++;
	return idx;
}

addwithlocal(c: ref CC): int
{
	na := array[c.nvar + 1] of string;
	for(i := 0; i < c.nvar; i++)
		na[i] = c.vars[i];
	na[c.nvar] = "<with>";
	c.vars = na;
	c.nvar++;
	return c.nvar - 1;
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

parseClassElement(): ref Node
{
	staticf := 0;
	kind := 0;
	gen := 0;
	asyncf := 0;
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
			if(punc("{")){
				e := mknode(NK_CELT);
				e.iv = CE_STATIC | CE_SBLOCK;
				e.a = parseBlock();
				return e;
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
		if(nm != "(" && nm != "=" && nm != ";"){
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
		e.a = parseAssign();
		expectp("]");
		e.s = "";
	}else if(punc("#")){
		tp++;
		nm := expectid();
		e.iv = e.iv | CE_PRIVATE;
		e.s = "#" + nm;
	}else{
		t := cur();
		if(t.k == TK_ID || t.k == TK_STR || t.k == TK_NUM){
			if(t.k == TK_NUM)
				e.s = numkey(t);
			else
				e.s = t.s;
			tp++;
		}else{
			perr = "expected class element name";
			return nil;
		}
	}
	if(punc("(")){
		oldce := evallow;
		evallow = evallow | 16r340;
		if(e.s == "constructor" && classderive != 0 &&
		   kind == 0 && staticf == 0 &&
		   (e.iv & CE_COMPUTED) == 0)
			evallow = evallow | 16r80;
		oldaspc := asyncparse;
		oldgenc := genparse;
		oldinpc := inparams;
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
		body := parseBlock();
		asyncparse = oldaspc;
		genparse = oldgenc;
		inparams = oldinpc;
		evallow = oldce;
		mfn := mknode(NK_FUNC);
		mfn.s = e.s;
		mfn.kids = params;
		mfn.n = len params;
		mfn.a = body;
		e.b = mfn;
	}else{
		e.iv = e.iv | CE_FIELD;
		if(eatp("=")){
			oldcf := evallow;
			evallow = evallow | 16r40 | 16r100;
			oldaspf := asyncparse;
			asyncparse = 0;
			e.b = parseAssign();
			asyncparse = oldaspf;
			evallow = oldcf;
		}
		semi();
	}
	return e;
}

parseClass(): ref Node
{
	els: array of ref Node = nil;
	ne := 0;
	pnm := array[256] of {* => ""};
	pkd := array[256] of {* => 0};
	npn := 0;
	classdepth++;
	tp++;	# class
	n := mknode(NK_CLASS);
	n.s = "";
	if(cur().k == TK_ID && !ideq("extends") && !punc("{")){
		n.s = cur().s;
		tp++;
	}
	if(ideq("extends")){
		tp++;
		n.a = parseAssign();
	}
	oldcd := classderive;
	classderive = 0;
	if(n.a != nil)
		classderive = 1;
	expectp("{");
	while(perr == "" && tp < ntok && !punc("}")){
		if(eatp(";"))
			continue;
		e := parseClassElement();
		if(e == nil)
			break;
		if((e.iv & CE_PRIVATE) != 0){
			kd := 1;
			if((e.iv & (CE_FIELD | CE_SBLOCK)) == 0){
				kk := (e.iv & CE_KINDMASK) >> 1;
				if(kk == 0)
					kd = 2;
				else if(kk == 1)
					kd = 3;
				else
					kd = 4;
			}
			for(i := 0; i < npn; i++)
				if(pnm[i] == e.s &&
				   !(kd >= 3 && pkd[i] >= 3 && kd != pkd[i]))
					perr = "SyntaxError: duplicate private name";
			if(npn < len pnm){
				pnm[npn] = e.s;
				pkd[npn] = kd;
				npn++;
			}
		}
		els = listadd(els, ne, e);
		ne++;
	}
	expectp("}");
	n.kids = els;
	n.n = ne;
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
	else if(b0 != nil && b0.k == NK_FUNCDECL)
		n.iv = 1;
	else if(b0 != nil && b0.k == NK_CLASSDECL)
		perr = "SyntaxError: class declaration in statement position";
	else if(b0 != nil && b0.k == NK_VAR && b0.s != "var")
		perr = "SyntaxError: lexical declaration in statement position";
	n.b = wrapDecl(b0);
	if(ideq("else")){
		tp++;
		c0 := parseSingleStmt();
		if(c0 != nil && c0.k == NK_LABEL && c0.iv != 0)
			perr = "SyntaxError: function declaration in statement position";
		else if(c0 != nil && c0.k == NK_FUNCDECL)
			n.iv = 1;
		else if(c0 != nil && c0.k == NK_CLASSDECL)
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
	(bn, nbn) := collectVarNames(nil, 0, body);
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
	semi();
	return n;
}

parseFor(): ref Node
{
	oldno := noin;
	tp++;
	expectp("(");
	n := mknode(NK_FOR);
	if(punc(";")){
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
			tp++;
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
			tp++;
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
		n.a = e;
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
	if(cur().k == TK_ID && !punc(";")){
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
				if(kwd(orig))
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
			tp++;
			expectp(":");
		}else{
			perr = "expected case";
			break;
		}
		c.kids = nil;
		c.n = 0;
		while(tp < ntok && !punc("}") && !ideq("case") && !ideq("default")){
			s := wrapDecl(parseStatement());
			if(s != nil){
				c.kids = listadd(c.kids, c.n, s);
				c.n++;
			}
		}
		n.kids = listadd(n.kids, n.n, c);
		n.n++;
	}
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
		if(punc("{")){
			isexpr = 0;
			body = parseBlock();
		}else
			body = parseAssign();
		return mkarrow(params, 1, body, isexpr);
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
			perr = "invalid assignment target";
			return n;
		}
		n.iv = 1;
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
	n.b = parseAssign();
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
	if(t.k == TK_ID && t.s == "yield" && genparse > 0){
		if(noyield != 0){
			perr = "SyntaxError: unexpected yield";
			return mkid("yield");
		}
		if(inparams != 0)
			perr = "SyntaxError: YieldExpression not permitted";
		tp++;
		n := mknode(NK_YIELD);
		if(punc("*")){
			tp++;
			n.iv = 1;
			n.a = parseAssign();
		}else if(punc(";") || punc("}") || punc(")") ||
			punc(",") || punc("]") || cur().k == TK_EOF ||
			cur().nl != 0)
			n.a = nil;
		else
			n.a = parseAssign();
		return n;
	}
	if(t.k == TK_ID && t.s == "await" && asyncparse > 0){
		if(inparams != 0)
			perr = "SyntaxError: AwaitExpression not permitted";
		tp++;
		n := mknode(NK_AWAIT);
		n.a = parseUnary();
		return n;
	}
	if(t.k == TK_PUNC && (t.s == "+" || t.s == "-" || t.s == "!" ||
	   t.s == "~" || t.s == "++" || t.s == "--")){
		op := t.s;
		tp++;
		if(op == "++" || op == "--"){
			n := mknode(NK_PRE);
			n.s = op;
			n.a = parseUnary();
			return n;
		}
		n := mknode(NK_UN);
		n.s = op;
		n.a = parseUnary();
		return n;
	}
	if(t.k == TK_ID && t.esc == 0 &&
	   (t.s == "typeof" || t.s == "void" || t.s == "delete")){
		op := t.s;
		tp++;
		n := mknode(NK_UN);
		n.s = op;
		n.a = parseUnary();
		return n;
	}
	if(t.k == TK_ID && t.s == "new" && t.esc == 0){
		n: ref Node;
		ctor: ref Node;
		tp++;
		if(punc(".") && tp + 1 < ntok &&
		   tokstr(tp+1) == "target" && tokescget(tp+1) == 0){
			if((evallow & 16r40) == 0)
				perr = "SyntaxError: new.target not allowed";
			tp += 2;
			return mknode(NK_NEWTARGET);
		}
		n = mknode(NK_NEW);
		if(cur().k == TK_ID && cur().s == "new")
			ctor = parseUnary();
		else
			ctor = parsePrimary();
		# constructor expression: member accesses but not calls
		for(;;){
			if(ctor == nil)
				break;
			if(punc(".")){
				tp++;
				if(punc("#")){
					tp++;
					nm := expectid();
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
					n.kids = listadd(n.kids, n.n, sp);
					n.n++;
				}else{
					arg := parseAssign();
					n.kids = listadd(n.kids, n.n, arg);
					n.n++;
				}
				if(!eatp(",")) break;
			}
			expectp(")");
			noin = spc;
		}
		return parsePostfix(n);
	}
	e := parsePrimary();
	return parsePostfix(e);
}

parsePostfix(e: ref Node): ref Node
{
	for(;;){
		if(e == nil) return e;
		if(cur().k == TK_TMPL && (cur().iv & 2) == 0){
			if(e.opt != 0)
				perr = "SyntaxError: tagged template with optional chain";
			tn := mknode(NK_CALL);
			tn.a = e;
			tn.kids = nil;
			tn.n = 0;
			arr := mknode(NK_ARRAY);
			arr.kids = nil;
			arr.n = 0;
			subs: array of ref Node = nil;
			ns := 0;
			for(;;){
				tt := cur();
				if(tt.k != TK_TMPL){
					perr = "SyntaxError: expected template";
					break;
				}
				tp++;
				arr.kids = listadd(arr.kids, arr.n,
					mkstrn(tt.s));
				arr.n++;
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
			tmplsite++;
			tmpln.iv = tmplsite;
			tn.kids = listadd(nil, 0, tmpln);
			for(si := 0; si < ns; si++)
				tn.kids = listadd(tn.kids, si + 1,
					subs[si]);
			tn.n = ns + 1;
			e = tn;
			continue;
		}
		if(punc(".") || punc("?.")){
			isopt := 0;
			if(punc("?.")){
				isopt = 1;
				if(e.k == NK_SUPER)
					perr = "SyntaxError: optional chain on super";
				if(e.k == NK_NEW)
					perr = "SyntaxError: optional chain in new expression";
			}
			tp++;
			if(punc("#")){
				tp++;
				nm := expectid();
				if(classdepth == 0 &&
				   evalprivhas("#" + nm) == 0)
					perr = "SyntaxError: private name outside class";
				n := mknode(NK_PRIVMEMBER);
				n.a = e;
				n.s = "#" + nm;
				n.opt = e.opt | isopt;
				e = n;
				continue;
			}
			name := expectid();
			n := mknode(NK_MEMBER);
			n.a = e;
			n.s = name;
			n.opt = e.opt | isopt;
			e = n;
			continue;
		}
		if(punc("[")){
			tp++;
			n := mknode(NK_INDEX);
			n.a = e;
			n.opt = e.opt;
			spi := noin;
			noin = 0;
			n.b = parseExpr();
			noin = spi;
			expectp("]");
			e = n;
			continue;
		}
		if(punc("(")){
			tp++;
			n := mknode(NK_CALL);
			n.a = e;
			n.opt = e.opt;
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
					n.kids = listadd(n.kids, n.n, sp);
					n.n++;
				}else{
					arg := parseAssign();
					n.kids = listadd(n.kids, n.n, arg);
					n.n++;
				}
				if(!eatp(",")) break;
			}
			expectp(")");
			noin = spc;
			e = n;
			continue;
		}
		if((punc("++") || punc("--")) && toknlget(tp) == 0){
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
		(t.k == TK_PUNC && t.s == "[");
}

parsePrimary(): ref Node
{
	t := cur();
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
		if((t.iv & 1) == 0)
			return res;
		for(;;){
			ex := parseExpr();
			if(perr != "")
				return res;
			bn := mknode(NK_BIN);
			bn.s = "+";
			bn.a = res;
			bn.b = ex;
			res = bn;
			ct := cur();
			if(ct.k != TK_TMPL){
				perr = "expected template continuation";
				return res;
			}
			tp++;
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
		if(t.s == "await" && asyncparse > 0){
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
			if((evallow & 16r180) == 0)
				perr = "SyntaxError: super not allowed";
			tp++;
			return mknode(NK_SUPER);
		}
		if(t.s == "import"){
			tp++;
			expectp("(");
			n := mknode(NK_DIMPORT);
			n.a = parseAssign();
			if(eatp(","))
				n.b = parseAssign();
			expectp(")");
			return n;
		}
		if(t.s == "function")
			return parseFunctionExpr(0);
		if(t.s == "async" && t.esc == 0 && tp + 1 < ntok &&
		   tokstr(tp+1) == "function" &&
		   tokescget(tp+1) == 0){
			tp++;
			return parseFunctionExpr(1);
		}
		if(t.s == "async" && t.esc == 0 && tp + 1 < ntok &&
		   (tokstr(tp+1) == "(" ||
		    (tokkind(tp+1) == TK_ID && tokstr(tp+1) != "await"))){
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
					asyncparse = 1;
					inparams = 0;
					if(punc("{")){
						aexpr = 0;
						abody = parseBlock();
					}else
						abody = parseAssign();
					asyncparse = oldasp3;
					inparams = oldinp3;
					ar := mkarrow(aparams,
						len aparams, abody, aexpr);
					ar.iv = ar.iv | F_ASYNC;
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
				asyncparse = 1;
				inparams = 0;
				if(punc("{")){
					aexpr2 = 0;
					abody2 = parseBlock();
				}else
					abody2 = parseAssign();
				asyncparse = oldasp4;
				inparams = oldinp4;
				ar2 := mkarrow(aparams2, 1, abody2,
					aexpr2);
				ar2.iv = ar2.iv | F_ASYNC;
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
		return mkid(t.s);
	}
	if(punc("#")){
		tp++;
		nm := expectid();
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
			if(punc("{")){
				isexpr = 0;
				body = parseBlock();
			}else
				body = parseAssign();
			return mkarrow(params, len params, body, isexpr);
		}
		tp = save;
		perr = savd;
		tp++;
		snp := noin;
		noin = 0;
		e := parseExpr();
		noin = snp;
		expectp(")");
		if(e != nil)
			e.paren = 1;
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
				n.kids = listadd(n.kids, n.n, nil);
				n.n++;
				tp++;
				continue;
			}
			if(punc("...")){
				tp++;
				sv := parseAssign();
				sp := mknode(NK_SPREAD);
				sp.a = sv;
				n.kids = listadd(n.kids, n.n, sp);
				n.n++;
			}else{
				e := parseAssign();
				n.kids = listadd(n.kids, n.n, e);
				n.n++;
			}
			if(!eatp(",")) break;
		}
		expectp("]");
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
			propstart := tokp0get(tp);
			computed := 0;
			kind := 0;
			gen := 0;
			asyncf := 0;
			if(ideq("async") && tp + 1 < ntok &&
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
				kexpr = parseAssign();
				expectp("]");
			}else if(cur().k == TK_ID || cur().k == TK_STR ||
			   cur().k == TK_NUM){
				keyk = cur().k;
				if(keyk == TK_NUM)
					key = numkey(cur());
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
				evallow = evallow | 16r340;
				expectp("(");
				(nilp2, params) := parseParams();
				badset := kind == OF_SET &&
					(len params != 1 ||
					 (len params == 1 &&
					  (params[0].iv & 1) != 0));
				if((kind == OF_GET && len params != 0) ||
				   badset){
					perr = "SyntaxError: invalid accessor";
					break;
				}
				mbody := parseBlock();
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
							perr = "SyntaxError: duplicate __proto__ property";
						hasproto = 1;
					}
					p.a = parseAssign();
				}else{
					if(keyk != TK_ID)
						perr = "SyntaxError: invalid shorthand property";
					else if(kwd(key))
						perr = "SyntaxError: reserved word as identifier";
					p.a = mkid(key);
				}
			}
			n.kids = listadd(n.kids, n.n, p);
			n.n++;
			if(!eatp(",")) break;
		}
		expectp("}");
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
};

CC: adt {
	parent:	ref CC;
	f:	ref JsRead->Func;
	params:	array of string;
	nparam:	int;
	vars:	array of string;
	nvar:	int;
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
	withs:	array of int;
	nwith:	int;
	fins:	array of ref FinCtx;
	nfin:	int;
	fname:	string;
	pendlabels:	array of string;
	npendlabels:	int;
	derivedctor:	int;
	scripteval:	int;
};

ccnew(parent: ref CC): ref CC
{
	c := ref CC;
	c.parent = parent;
	c.params = nil;
	c.vars = nil;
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
	c.fins = nil;
	c.nfin = 0;
	c.pendlabels = nil;
	c.npendlabels = 0;
	c.derivedctor = 0;
	c.scripteval = 0;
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
emitExitFin(c: ref CC, k: int)
{
	for(j := c.nfin - 1; j >= 0; j--){
		fc := c.fins[j];
		if(k >= 0 && fc.d <= k)
			break;
		if(fc.inbody != 0)
			emitop(c, "drop");
		else{
			p := emitgosub(c);
			addfinpos(fc, p);
		}
	}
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

addvar(c: ref CC, name: string): int
{
	for(i := 0; i < c.nvar; i++)
		if(c.vars[i] == name)
			return i;
	na := array[c.nvar + 1] of string;
	for(i = 0; i < c.nvar; i++)
		na[i] = c.vars[i];
	na[c.nvar] = name;
	c.vars = na;
	c.nvar++;
	return c.nvar - 1;
}

addparam(c: ref CC, name: string): int
{
	for(i := 0; i < c.nparam; i++)
		if(c.params[i] == name)
			return i;
	na := array[c.nparam + 1] of string;
	for(i = 0; i < c.nparam; i++)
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
	if(name[0] == ' ' || name[0] == '#')
		return 1;
	if(len name >= 3 && name[0] == '$'){
		if(name[1] == 'b' && (name[2] == 'f' || name[2] == 'l'))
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
	for(i := 0; i < c.nparam; i++)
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

# predeclare hoisted vars and function declarations
collectDecls(c: ref CC, n: ref Node)
{
	if(n == nil) return;
	case n.k {
	NK_VAR =>
		if(n.gl != 0){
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
		addvar(c, n.s);
	NK_CLASSDECL =>
		if(n.gl == 0){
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
	NK_IF or NK_WHILE or NK_DOWHILE or NK_LABEL =>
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

annexPrepare(prog: ref Node)
{
	annexnames = nil;
	topnames = nil;
	nbfn = 0;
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
	for(i = 0; i < prog.n; i++)
		if(prog.kids[i] != nil)
			annexScan(prog.kids[i], lns, nil);
}

collectVarNames(nnames: array of string, nn: int, n: ref Node): (array of string, int)
{
	if(n == nil) return (nnames, nn);
	case n.k {
	NK_VAR =>
		for(i := 0; i < n.n; i++){
			if(n.kids[i] == nil)
				continue;
			if(n.kids[i].a != nil &&
			   (n.kids[i].a.k == NK_ARRAY ||
			    n.kids[i].a.k == NK_OBJECT)){
				nnames = patAllNames(nnames, n.kids[i].a);
				nn = len nnames;
			}else{
				nnames = addname(nnames, nn, n.kids[i].s);
				nn = len nnames;
			}
		}
	NK_FUNCDECL =>
		nnames = addname(nnames, nn, n.s);
		nn = len nnames;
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
	if(fd.k != NK_ARROW && body != nil && body.k == NK_BLOCK){
		for(di := 0; di < body.n; di++){
			st := body.kids[di];
			if(st == nil || st.k != NK_STR)
				break;
			if(st.s == "use strict")
				strict = 1;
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
		e1 := checkNode(cn.a, outerstrict);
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
				e6 := checkNode(el.a, outerstrict);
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

checkNode(n: ref Node, strict: int): string
{
	if(n == nil)
		return "";
	case n.k {
	NK_BLOCK =>
		ebc := checkBlockDecls(n, strict);
		if(ebc != "")
			return ebc;
		for(i := 0; i < n.n; i++){
			ek := checkNode(n.kids[i], strict);
			if(ek != "")
				return ek;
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
	NK_ASSIGN =>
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
		if(strict != 0 && n.a != nil && n.a.k == NK_IDENT &&
		   badstrictname(n.a.s) != 0)
			return "SyntaxError: Unexpected eval or arguments in strict mode";
		return checkNode(n.a, strict);
	NK_UN =>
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
	emitExitFin(c, k);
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
			emitExitFin(c, k);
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
	for(i := 0; i < n.n && c.err == ""; i++)
		gen(c, n.kids[i]);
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
		for(i := 0; i < n.n && c.err == ""; i++)
			if(n.kids[i] != nil &&
			   n.kids[i].k == NK_FUNCDECL)
				gen(c, n.kids[i]);
		for(i = 0; i < n.n && c.err == ""; i++)
			if(n.kids[i] != nil &&
			   n.kids[i].k != NK_FUNCDECL)
				gen(c, n.kids[i]);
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
				   (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT))
					continue;
				if(d.b != nil)
					genExpr(c, d.b);
				else
					emitop(c, "undefined");
				tp0 := newtemp(c);
				putloc(c, tp0);
				emitopatom(c, "get_var",
					atomid(rc, "__glxset"));
				pushstr(c, d.s);
				getloc(c, tp0);
				emitop(c, "call2");
				emitop(c, "drop");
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
				genExpr(c, d.b);
				infername(c, d.b, d.s);
				storeName(c, d.s, 0);
				if(n.s == "var" && c.scripteval == 0)
					emitdynset(c, d.s);
			}else if(n.s != "var"){
				emitop(c, "undefined");
				storeName(c, d.s, 0);
			}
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
			storeName(c, n.s, 0);
			if(n.iv == 1){
				nmx := n.s;
				if(n.d != nil)
					nmx = n.d.s;
				# copy the stored function object out (the name may be
				# aliased to a block-local inside a catch or block)
				emitopatom(c, "get_var",
					atomid(rc, "__dynsetvar"));
				pushstr(c, nmx);
				loadName(c, n.s);
				emitop(c, "call2");
				emitop(c, "drop");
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
			storeName(c, n.s, 0);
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
		ctrlpop(c);
		if(n.iv > 0)
			popLexAliases(c, n.iv - 1);
	NK_FORIN =>
		genForIn(c, n);
	NK_RETURN =>
		if(n.a != nil) genExpr(c, n.a);
		else emitop(c, "undefined");
		if(c.derivedctor != 0){
			emitop(c, "check_ctor_return");
			jf := emitjump(c, "if_false");
			emitop(c, "drop");
			if(c.thislocal >= 0){
				emitop(c, "get_loc_checkthis");
				emit16(c, c.thislocal);
			}
			patch(c, jf);
		}
		if(c.nfin > 0){
			rt := newtemp(c);
			putloc(c, rt);
			emitExitFin(c, -1);
			getloc(c, rt);
		}
		emitop(c, "return");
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
genExpr(c: ref CC, n: ref Node)
{
	if(n == nil || c.err != "") return;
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
		lid := addvar(c, " <tmpl" +
			sys->sprint("%d", n.iv) + ">");
		getloc(c, lid);
		emitop(c, "undefined");
		emitop(c, "strict_eq");
		jdef := emitjump(c, "if_false");
		emitopatom(c, "get_var", atomid(rc, " <tmpl>"));
		genExpr(c, n.a);
		emitop(c, "call1");
		putloc(c, lid);
		patch(c, jdef);
		getloc(c, lid);
	NK_AWAIT =>
		genExpr(c, n.a);
		emitop(c, "await");
	NK_YIELD =>
		if(n.iv == 1){
			c.err = "SyntaxError: yield* is not supported";
		}else{
			if(n.a != nil)
				genExpr(c, n.a);
			else
				emitop(c, "undefined");
			emitop(c, "yield");
			jy := emitjump(c, "if_false");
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
			emitop(c, "nip");
			emitop(c, "drop");
			emitop(c, "undefined");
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
		else{
			for(i := 0; i < n.n; i++){
				if(n.kids[i] == nil)
					emitop(c, "undefined");
				else
					genExpr(c, n.kids[i]);
			}
			emitop(c, "array_from");
			emit16(c, n.n);
		}
	NK_OBJECT =>
		emitop(c, "object");
		for(i := 0; i < n.n; i++){
			p := n.kids[i];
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
			if((evallow & 16r100) == 0){
				c.err = "SyntaxError: super property not allowed";
				return;
			}
			loadName(c, "this");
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
			if((evallow & 16r100) == 0){
				c.err = "SyntaxError: super property not allowed";
				return;
			}
			loadName(c, "this");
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
		emitop(c, "import");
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

loadName(c: ref CC, name: string)
{
	if(c.nwith == 0 || iswithname(name) == 0){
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
		emitopatom(c, "get_var", atomid(rc, name));
	1 =>
		if(idx < 4){
			emitop(c, "get_arg" + sys->sprint("%d", idx));
		}else{
			emitop(c, "get_arg");
			emit16(c, idx);
		}
	2 =>
		li := idx + c.nparam;
		if(li < 4)
			emitop(c, "get_loc" + sys->sprint("%d", li));
		else{
			emitop(c, "get_loc");
			emit16(c, li);
		}
		if(islex(c, name))
			emit_tdzcheck(c, name);
	3 =>
		if(idx < 4)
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
	if(c.nwith == 0 || iswithname(name) == 0){
		storeNameCore(c, name, keep);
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
	storeNameCore(c, name, 0);
	patchto(c, pos, c.ncode);
}

storeNameCore(c: ref CC, name: string, keep: int)
{
	(k, idx) := resolve(c, name);
	if(keep != 0)
		emitop(c, "dup");
	case k {
	0 =>
		if(c.strict != 0)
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
		if(li < 4)
			emitop(c, "put_loc" + sys->sprint("%d", li));
		else{
			emitop(c, "put_loc");
			emit16(c, li);
		}
	3 =>
		if(idx < 4)
			emitop(c, "put_var_ref" + sys->sprint("%d", idx));
		else{
			emitop(c, "put_var_ref");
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
		pushstr(c, "<home_object>");
		emitop(c, "call1");
		return;
	}
	c.err = "SyntaxError: super property not allowed";
}

emitSuperCtor(c: ref CC)
{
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
			emitop(c, "drop");
			emitop(c, "push_1");
			emitop(c, "add");
		}
	}
	emitop(c, "drop");
}

genCall(c: ref CC, n: ref Node)
{
	if(n.a != nil && n.a.k == NK_SUPER){
		if((evallow & 16r80) == 0){
			c.err = "SyntaxError: super call not allowed";
			return;
		}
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
		emitop(c, "undefined");
		return;
	}
	if(n.a != nil && n.a.k == NK_MEMBER && n.a.a.k == NK_SUPER){
		loadName(c, "this");
		emitHome(c);
		emitop(c, "get_super");
		emitopatom(c, "push_atom_value", atomid(rc, n.a.s));
		emitop(c, "get_array_el");
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(n.a != nil && n.a.k == NK_INDEX && n.a.a.k == NK_SUPER){
		loadName(c, "this");
		emitHome(c);
		emitop(c, "get_super");
		genExpr(c, n.a.b);
		emitop(c, "get_array_el");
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
		(k, idx) := resolve(c, "eval");
		if(k == 0 || k == 4){
			loadName(c, "this");
			emitopatom(c, "get_var", atomid(rc, "__directeval"));
			for(i := 0; i < n.n; i++)
				genExpr(c, n.kids[i]);
			emitop(c, "call_method");
			emit16(c, n.n);
			return;
		}
	}
	if(n.a != nil && n.a.k == NK_IDENT && c.nwith > 0 &&
	   iswithname(n.a.s)){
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
			if(c.nwith > 0 && iswithname(n.a.s)){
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
		if(n.a != nil && n.a.k == NK_MEMBER){
			genExpr(c, n.a.a);
			emitopatom(c, "push_atom_value", atomid(rc, n.a.s));
			emitop(c, "delete");
			return;
		}
		if(n.a != nil && n.a.k == NK_INDEX){
			genExpr(c, n.a.a);
			genExpr(c, n.a.b);
			emitop(c, "delete");
			return;
		}
		if(n.a != nil && n.a.k == NK_IDENT && c.nwith > 0 &&
		   iswithname(n.a.s)){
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
	if(t != nil && t.k == NK_IDENT){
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
		loadName(c, "this");
		emitHome(c);
		emitop(c, "get_super");
		emitopatom(c, "push_atom_value", atomid(rc, t.s));
		emitop(c, "get_super_value");
		if(prefix != 0){
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, c.t1);
			loadName(c, "this");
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
			loadName(c, "this");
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
		loadName(c, "this");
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
		genExpr(c, t.a);
		putloc(c, c.t0);
		getloc(c, c.t0);
		emitopatom(c, "get_field", atomid(rc, t.s));
		if(prefix != 0){
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, c.t1);
			getloc(c, c.t0);
			getloc(c, c.t1);
			emitopatom(c, "put_field", atomid(rc, t.s));
			getloc(c, c.t1);
		}else{
			if(n.s == "++") emitop(c, "post_inc");
			else emitop(c, "post_dec");
			putloc(c, c.t1);
			getloc(c, c.t0);
			getloc(c, c.t1);
			emitopatom(c, "put_field", atomid(rc, t.s));
		}
		return;
	}
	if(t != nil && t.k == NK_INDEX){
		genExpr(c, t.a);
		putloc(c, c.t0);
		genExpr(c, t.b);
		emitop(c, "to_propkey");
		putloc(c, c.t1);
		getloc(c, c.t0);
		getloc(c, c.t1);
		emitop(c, "get_array_el");
		if(prefix != 0){
			if(n.s == "++") emitop(c, "inc");
			else emitop(c, "dec");
			putloc(c, c.t2);
			getloc(c, c.t0);
			getloc(c, c.t1);
			getloc(c, c.t2);
			emitop(c, "put_array_el");
			getloc(c, c.t2);
		}else{
			if(n.s == "++") emitop(c, "post_inc");
			else emitop(c, "post_dec");
			putloc(c, c.t2);
			getloc(c, c.t0);
			getloc(c, c.t1);
			getloc(c, c.t2);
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
	}
	return 0;
}

immutableName(c: ref CC, name: string): int
{
	if(c.fname == "" || c.fname != name)
		return 0;
	for(j := 0; j < c.nalias; j++)
		if(c.aliasFrom[j] == name)
			return 0;
	for(i := 0; i < c.nparam; i++)
		if(c.params[i] == name)
			return 0;
	return 1;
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

genBindArray(c: ref CC, pat: ref Node, t: int)
{
	getloc(c, t);
	emitop(c, "for_of_start");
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
	emitop(c, "iterator_close");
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
		if((p.iv & OF_COMPUTED) != 0){
			genExpr(c, p.c);
			emitop(c, "to_propkey");
			kt := newtemp(c);
			putloc(c, kt);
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
		getloc(c, t);
		storeName(c, pat.s, 0);
	NK_ASSIGN =>
		getloc(c, t);
		emitop(c, "undefined");
		emitop(c, "strict_eq");
		jf := emitjump(c, "if_false");
		genExpr(c, pat.b);
		if(pat.a != nil && pat.a.k == NK_IDENT &&
		   pat.a.paren == 0)
			infername(c, pat.b, pat.a.s);
		putloc(c, t);
		patch(c, jf);
		genBind(c, pat.a, t);
	NK_REST =>
		genBind(c, pat.a, t);
	NK_MEMBER =>
		if(pat.a.k == NK_SUPER){
			loadName(c, "this");
			emitHome(c);
			emitop(c, "get_super");
			emitopatom(c, "push_atom_value",
				atomid(rc, pat.s));
			getloc(c, t);
			emitop(c, "put_super_value");
		}else{
			genExpr(c, pat.a);
			getloc(c, t);
			emitopatom(c, "put_field", atomid(rc, pat.s));
		}
	NK_INDEX =>
		if(pat.a.k == NK_SUPER){
			loadName(c, "this");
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
		na := array[c.nalias + 1] of string;
		nb := array[c.nalias + 1] of string;
		for(j := 0; j < c.nalias; j++){
			na[j] = c.aliasFrom[j];
			nb[j] = c.aliasTo[j];
		}
		na[c.nalias] = k.d.s;
		nb[c.nalias] = k.s;
		c.aliasFrom = na;
		c.aliasTo = nb;
		c.nalias++;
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
	na := array[c.nalias + 1] of string;
	nb := array[c.nalias + 1] of string;
	for(j := 0; j < c.nalias; j++){
		na[j] = c.aliasFrom[j];
		nb[j] = c.aliasTo[j];
	}
	na[c.nalias] = fromName;
	nb[c.nalias] = toName;
	c.aliasFrom = na;
	c.aliasTo = nb;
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
		for(i := 0; i < body.n; i++){
			k := body.kids[i];
			if(k != nil && k.k == NK_FUNCDECL)
				gen(c, k);
		}
		for(i = 0; i < body.n; i++){
			k := body.kids[i];
			if(k == nil || k.k == NK_FUNCDECL)
				continue;
			gen(c, k);
		}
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
	}
}

blockRename(n: ref Node)
{
	if(n == nil)
		return;
	case n.k {
	NK_BLOCK =>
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
	NK_IF or NK_WHILE or NK_DOWHILE or NK_LABEL =>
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
		blockRename(n.b);
		blockRename(n.c);
		blockRename(n.d);
	NK_TRY =>
		blockRename(n.a);
		blockRename(n.b);
		blockRename(n.c);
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

genAssign(c: ref CC, n: ref Node)
{
	t := n.a;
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
		if(pk == 0 && evalprivhas(t.s) != 0){
			genExpr(c, t.a);
			putloc(c, c.t0);
			if(n.s != "="){
				emitopatom(c, "get_var",
					atomid(rc, "__privget"));
				getloc(c, c.t0);
				emitPrivBind(c, t.s);
				emitop(c, "call2");
				genExpr(c, n.b);
				emitop(c, binop(n.s[0:len n.s - 1]));
				putloc(c, c.t1);
			}else{
				genExpr(c, n.b);
				putloc(c, c.t1);
			}
			setnm := t.s;
			if(evalprivhas(t.s + "<set>") != 0)
				setnm = t.s + "<set>";
			emitopatom(c, "get_var",
				atomid(rc, "__privset"));
			getloc(c, c.t0);
			emitPrivBind(c, setnm);
			getloc(c, c.t1);
			emitop(c, "call3");
			return;
		}
		genExpr(c, t.a);
		putloc(c, c.t0);
		if(n.s != "=" && (pk & 1) != 0){
			getloc(c, c.t0);
			loadName(c, t.s);
			emitop(c, "get_private_field");
			genExpr(c, n.b);
			emitop(c, binop(n.s[0:len n.s - 1]));
			putloc(c, c.t1);
		}else{
			genExpr(c, n.b);
			putloc(c, c.t1);
		}
		if((pk & 1) != 0){
			getloc(c, c.t0);
			getloc(c, c.t1);
			loadName(c, t.s);
			emitop(c, "put_private_field");
		}else if((pk & 8) != 0){
			getloc(c, c.t0);
			loadName(c, t.s + " <s>");
			emitop(c, "check_brand");
			getloc(c, c.t1);
			emitop(c, "call_method");
			emit16(c, 1);
			emitop(c, "drop");
		}else{
			getloc(c, c.t0);
			if((pk & 4) != 0)
				loadName(c, t.s + " <g>");
			else
				loadName(c, t.s);
			emitop(c, "check_brand");
			emitop(c, "nip");
			emitop(c, "drop");
			emitopatom(c, "push_atom_value",
				atomid(rc, "private setter is undefined"));
			emitop(c, "throw");
		}
		getloc(c, c.t1);
		return;
	}
	if(t != nil && t.k == NK_MEMBER && t.a.k == NK_SUPER){
		genExpr(c, n.b);
		putloc(c, c.t1);
		loadName(c, "this");
		emitHome(c);
		emitop(c, "get_super");
		emitopatom(c, "push_atom_value", atomid(rc, t.s));
		getloc(c, c.t1);
		emitop(c, "put_super_value");
		getloc(c, c.t1);
		return;
	}
	if(t != nil && t.k == NK_INDEX && t.a.k == NK_SUPER){
		genExpr(c, n.b);
		putloc(c, c.t1);
		loadName(c, "this");
		emitHome(c);
		emitop(c, "get_super");
		genExpr(c, t.b);
		emitop(c, "to_propkey");
		getloc(c, c.t1);
		emitop(c, "put_super_value");
		getloc(c, c.t1);
		return;
	}
	if(t != nil && t.k == NK_IDENT){
		if(n.s == "="){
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
		genExpr(c, t.a);
		putloc(c, c.t0);
		if(n.s != "="){
			getloc(c, c.t0);
			emitopatom(c, "get_field", atomid(rc, t.s));
			genExpr(c, n.b);
			emitop(c, binop(n.s[0:len n.s - 1]));
			putloc(c, c.t1);
		}else{
			genExpr(c, n.b);
			putloc(c, c.t1);
		}
		getloc(c, c.t0);
		getloc(c, c.t1);
		emitopatom(c, "put_field", atomid(rc, t.s));
		getloc(c, c.t1);
		return;
	}
	if(t != nil && t.k == NK_INDEX){
		genExpr(c, t.a);
		putloc(c, c.t0);
		genExpr(c, t.b);
		emitop(c, "to_propkey");
		putloc(c, c.t1);
		if(n.s != "="){
			getloc(c, c.t0);
			getloc(c, c.t1);
			emitop(c, "get_array_el");
			genExpr(c, n.b);
			emitop(c, binop(n.s[0:len n.s - 1]));
			putloc(c, c.t2);
		}else{
			genExpr(c, n.b);
			putloc(c, c.t2);
		}
		getloc(c, c.t0);
		getloc(c, c.t1);
		getloc(c, c.t2);
		emitop(c, "put_array_el");
		getloc(c, c.t2);
		return;
	}
	c.err = "invalid assignment target";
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
	genExpr(c, n.b);
	isof := n.s == "of";
	if(isof)
		emitop(c, "for_of_start");
	else
		emitop(c, "for_in_start");
	jnext := emitjump(c, "goto");
	bodytop := c.ncode;
	if(tgt != nil && tgt.k == NK_VAR && tgt.n >= 1){
		d := tgt.kids[0];
		if(d.a != nil && (d.a.k == NK_ARRAY || d.a.k == NK_OBJECT)){
			tt := newtemp(c);
			putloc(c, tt);
			genBind(c, d.a, tt);
			if(tgt.s == "var")
				emitPatDyn(c, d.a);
		}else{
			storeName(c, d.s, 0);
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
		genExpr(c, tgt.a);
		emitop(c, "swap");
		emitopatom(c, "put_field", atomid(rc, tgt.s));
	}else{
		c.err = "unsupported for-in target";
		return;
	}
	ctrlpush(c, 1);
	gen(c, n.d);
	if(c.nctrl > 0)
		c.ctrls[c.nctrl - 1].ctarget = c.ncode;
	closeLexHead(c, tgt);
	lnext := c.ncode;
	ctrlpop(c);
	if(isof){
		emitop(c, "for_of_next");
		emitb(c, 0);
	}else
		emitop(c, "for_in_next");
	jback := emitjump(c, "if_false");
	patchto(c, jback, bodytop);
	emitop(c, "drop");
	if(isof)
		emitop(c, "iterator_close");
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
		genBind(c, n.d, tt);
		pushCatchAliases(c, n.iv);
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
		gen(c, n.a);
		emitop(c, "nip_catch");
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
	pushfin(c, fc);
	# outer catch marker handles exceptions leaving the try/catch part
	emitop(c, "catch");
	hpos := c.ncode;
	emit32(c, 0);
	if(n.b != nil){
		emitop(c, "catch");
		cpos := c.ncode;
		emit32(c, 0);
		gen(c, n.a);
		emitop(c, "nip_catch");
		jcatch := emitjump(c, "goto");
		patch(c, cpos);
		cptreset(c);
		genCatchBody(c, n);
		patch(c, jcatch);
	}else
		gen(c, n.a);
	emitop(c, "nip_catch");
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
	for(si0 := 0; si0 < n.n; si0++){
		cs0 := n.kids[si0];
		if(cs0 == nil)
			continue;
		for(sj0 := 0; sj0 < cs0.n; sj0++)
			if(cs0.kids[sj0] != nil &&
			   cs0.kids[sj0].k == NK_FUNCDECL)
				gen(c, cs0.kids[sj0]);
	}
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
		for(j := 0; j < cs.n; j++)
			if(cs.kids[j] == nil ||
			   cs.kids[j].k != NK_FUNCDECL)
				gen(c, cs.kids[j]);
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


genFunc(c: ref CC, n: ref Node): JsRead->V
{
	oldev := evallow;
	if(n.k != NK_ARROW)
		evallow = evallow | 16r40 | 16r200;
	if((n.iv & F_METHOD) != 0)
		evallow = evallow | 16r100;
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
	}
	if(isarrow == 0 || (oldev & 16r200) != 0)
		fc.allowargs = 1;
	for(i := 0; i < n.n; i++)
		addparam(fc, n.kids[i].s);
	for(i = 0; i < n.n; i++)
		if(n.kids[i].a != nil)
			collectPat(fc, n.kids[i].a);
	body := n.a;
	isexpr := isarrow != 0 && n.s == "expr";
	if(!isexpr && body != nil && body.k == NK_BLOCK){
		for(di := 0; di < body.n; di++){
			st := body.kids[di];
			if(st == nil || st.k != NK_STR)
				break;
			if(st.s == "use strict"){
				fc.strict = 1;
				break;
			}
		}
	}
	if(!isexpr)
		collectDecls(fc, body);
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
	nonsimplep := 0;
	for(i = 0; i < n.n; i++)
		if(n.kids[i].a != nil || n.kids[i].iv == 1)
			nonsimplep = 1;
	hasvararg := namein(fc.vars, fc.nvar, "arguments");
	if(isarrow == 0){
		argidx: int;
		if(nonsimplep != 0 && hasvararg != 0){
			hargs := addvar(fc, " <parguments>");
			emitop(fc, "special_object");
			emitb(fc, 1);
			putloc(fc, hargs);
			argidx = addvar(fc, "arguments");
			getloc(fc, hargs);
			putloc(fc, argidx);
		}else{
			argidx = addvar(fc, "arguments");
			emitop(fc, "special_object");
			emitb(fc, 1);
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
	for(i = 0; i < n.n; i++){
		kid := n.kids[i];
		if(kid.a != nil){
			tp1 := newtemp(fc);
			loadName(fc, kid.s);
			putloc(fc, tp1);
			genBind(fc, kid.a, tp1);
		}
	}
	if(isarrow == 0 && nonsimplep != 0 && hasvararg != 0)
		popAlias(fc);
	if((n.iv & F_GEN) != 0)
		emitop(fc, "initial_yield");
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
	if(isarrow != 0 && (oldev & 16r40) != 0)
		f.flags = f.flags | (1 << 6);
	if(isarrow != 0 && (oldev & 16r80) != 0)
		f.flags = f.flags | 16r80;
	if(isarrow != 0 && (oldev & 16r100) != 0)
		f.flags = f.flags | 16r100;
	if((n.iv & F_GEN) != 0)
		f.flags = f.flags | (1 << 4);
	if((n.iv & F_ASYNC) != 0)
		f.flags = f.flags | (1 << 5);
	if(isarrow == 0 && (n.iv & F_ASYNC) == 0 &&
	   (n.iv & F_METHOD) == 0)
		f.flags = f.flags | 1;	# has_prototype: an ordinary function
	fv: JsRead->V;
	fv.tag = JsRead->VFUNC;
	fv.f = f;
	return fv;
}

buildfunc(c: ref CC, name: string): ref JsRead->Func
{
	f := ref JsRead->Func;
	f.name = name;
	f.evalcap = 0;
	f.flags = 0;
	if(c.isarrow == 0)
		f.flags = f.flags | (1 << 6);	# non-arrow marker
	if(c.iseval != 0)
		f.flags = f.flags | (1 << 7);	# eval frame marker
	if(c.allowargs != 0)
		f.flags = f.flags | 16r200;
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
		else if(c.iseval != 0 && c.strict == 0)
			fl[c.nparam + i].flags = 16r100;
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
	evallow = 16r40 | 16r200;
	if(kind == 0)
		evallow = evallow | 16r100;
	else if(kind == 2)
		evallow = evallow | 16r180;
	fc := ccnew(c);
	fc.strict = 1;
	fc.direct = c.direct;
	fc.allowargs = 1;
	forcePrivCaptures(fc, c);
	fi: int;
	if(mfn != nil){
		for(fi = 0; fi < mfn.n; fi++)
			addparam(fc, mfn.kids[fi].s);
	}
	body: ref Node;
	body = nil;
	if(mfn != nil)
		body = mfn.a;
	if(body != nil)
		collectDecls(fc, body);
	for(fi = 0; fi < fc.nlex; fi++){
		emitopatom(fc, "get_var", atomid(rc, "__tdz"));
		putloc(fc, addvar(fc, fc.lexnames[fi]));
	}
	thisidx := -1;
	if(kind == 0){
		argidx0 := addvar(fc, "arguments");
		emitop(fc, "special_object");
		emitb(fc, 1);
		putloc(fc, argidx0);
		thisidx = addvar(fc, "this");
		emitop(fc, "push_this");
		putloc(fc, thisidx);
	}
	if(kind == 1){
		argidx := addvar(fc, "arguments");
		emitop(fc, "special_object");
		emitb(fc, 1);
		putloc(fc, argidx);
		thisidx = addvar(fc, "this");
		emitop(fc, "push_this");
		putloc(fc, thisidx);
		emitop(fc, "check_ctor");
	}else if(kind == 2){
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
		loadName(fc, " <super>");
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
	if(body != nil)
		genStmts(fc, body);
	if(kind == 2){
		emitop(fc, "get_loc_checkthis");
		emit16(fc, thisidx + fc.nparam);
	}else
		emitop(fc, "push_this");
	emitop(fc, "return");
	evallow = oldev2;
	if(fc.err != "" && c.err == "")
		c.err = fc.err;
	f := buildfunc(fc, "");
	if(kind == 0 || kind == 2){
		capv: JsRead->V;
		capv.tag = JsRead->VINT;
		capv.b = 16r100;
		if(kind == 2)
			capv.b = 16r180;
		f.props = array[1] of JsRead->Prop;
		f.props[0] = JsRead->Prop("@@caps", capv, 0);
		f.nprop = 1;
	}
	fv: JsRead->V;
	fv.tag = JsRead->VFUNC;
	fv.f = f;
	return fv;
}

# instance or static initializer function for fields and static blocks
genFieldsFunc(c: ref CC, els: array of ref Node, isstatic: int,
              needbrand: int): JsRead->V
{
	oldev3 := evallow;
	evallow = 0;
	fc := ccnew(c);
	fc.strict = 1;
	fc.direct = c.direct;
	forcePrivCaptures(fc, c);
	h := addvar(fc, " <home>");
	emitop(fc, "special_object");
	emitb(fc, 4);
	putloc(fc, h);
	tix := addvar(fc, "this");
	emitop(fc, "push_this");
	putloc(fc, tix);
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
			if(isstatic != 0)
				genStmts(fc, e.a);
			continue;
		}
		if((e.iv & CE_FIELD) == 0)
			continue;
		init: ref Node;
		init = e.b;
		emitop(fc, "push_this");
		if((e.iv & CE_PRIVATE) != 0){
			loadName(fc, e.s);
			if(init != nil)
				genExpr(fc, init);
			else
				emitop(fc, "undefined");
			emitop(fc, "define_private_field");
		}else if((e.iv & CE_COMPUTED) != 0){
			genExpr(fc, e.a);
			if(init != nil)
				genExpr(fc, init);
			else
				emitop(fc, "undefined");
			emitop(fc, "define_array_el");
			emitop(fc, "drop");
			emitop(fc, "drop");
		}else{
			if(init != nil)
				genExpr(fc, init);
			else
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
	derived := n.a != nil;
	haspriv := 0;
	hasipriv := 0;
	hasstaticpriv := 0;
	hasifield := 0;
	hasstatic := 0;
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
	# heritage, saved in a local for super()
	if(derived){
		genExpr(c, n.a);
		pv := addvar(c, " <super>");
		emitop(c, "dup");
		putloc(c, pv);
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
			vi := addvar(c, e.s);
			putloc(c, vi);
		}else{
			addvar(c, e.s);
			addvar(c, e.s + privsuffix(e.iv));
		}
		addpname(c, e.s, pk);
	}
	fivar := -1;
	if(hasifield != 0)
		fivar = addvar(c, " <fields>");
	# constructor
	ctorfn: ref Node;
	ctorfn = nil;
	if(ctoridx >= 0)
		ctorfn = n.kids[ctoridx].b;
	ckind := 1;
	if(derived)
		ckind = 2;
	cv := genClassFunc(c, ctorfn, ckind, fivar);
	pushfunc(c, cv);
	emitopatom(c, "define_class", atomid(rc, n.s));
	if(derived)
		emitb(c, 1);
	else
		emitb(c, 0);
	# stack: ctor proto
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
			putloc(c, addvar(c, e.s + privsuffix(e.iv)));
			putloc(c, addvar(c, e.s));
			continue;
		}
		mv := genClassFunc(c, e.b, 0, -1);
		if((e.iv & CE_COMPUTED) != 0){
			genExpr(c, e.a);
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
		fv := genFieldsFunc(c, n.kids, 0, hasipriv);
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
				putloc(c, addvar(c, e.s +
					privsuffix(e.iv)));
				putloc(c, addvar(c, e.s));
				continue;
			}
			mv := genClassFunc(c, e.b, 0, -1);
			if((e.iv & CE_COMPUTED) != 0){
				genExpr(c, e.a);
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
		sf := genFieldsFunc(c, n.kids, 1, 0);
		emitop(c, "dup");
		pushfunc(c, sf);
		emitop(c, "call_method");
		emit16(c, 0);
		emitop(c, "drop");
		emitop(c, "swap");
	}
	emitop(c, "drop");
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
	rc = r;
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
		evallow = parent.flags;
		if((parent.flags & 16r200) == 0)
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
	for(si := 0; si < len src; si++){
		ch := src[si];
		if(ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r')
			continue;
		if(ch == '"' || ch == '\''){
			q := ch;
			si++;
			lit := "";
			while(si < len src && src[si] != q){
				lit += src[si:si+1];
				si++;
			}
			if(lit == "use strict")
				st = 1;
		}
		break;
	}
	for(pi9 := 0; pi9 < prog.n; pi9++){
		s9 := prog.kids[pi9];
		if(s9 == nil || s9.k != NK_STR)
			break;
		if(s9.s == "use strict")
			st = 1;
	}
	# a direct eval is strict when the calling code is strict
	if(mode == 1 && parent != nil && (parent.jsmode & 1) != 0)
		st = 1;
	isroots := 0;
	if(parent != nil && (parent.flags & (1 << 15)) != 0 &&
	   parent.name == "<eval>")
		isroots = 1;
	if(mode == 1 && parent != nil && st == 0 && isroots == 0 &&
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
	if((evallow & 16r200) != 0)
		c.allowargs = 1;
	if(st == 0){
		forceRename = 1;
		annexPrepare(prog);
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
