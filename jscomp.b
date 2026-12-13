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

TK_EOF, TK_ID, TK_NUM, TK_STR, TK_PUNC, TK_BIG: con iota;

Tok: adt {
	k:	int;
	s:	string;
	rv:	real;
	iv:	int;
	nl:	int;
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
NK_SUPER, NK_NEWTARGET, NK_PRIVMEMBER: con iota;

Node: adt {
	k:	int;
	s:	string;
	iv:	int;
	rv:	real;
	a,b,c,d:	ref Node;
	kids:	array of ref Node;
	n:	int;
};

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

# ---------------- tokenizer ----------------

toks: array of Tok;
ntok: int;
tp: int;
perr: string;
srcs: string;
# capabilities inherited by eval code: 0x40 new.target, 0x80 super(),
# 0x100 super.prop, 0x200 arguments
evallow: int;
evalinit: int;
classdepth: int;
noin: int;
evalhomev: JsRead->V;
evalsuperv: JsRead->V;
has_evalhome: int;
has_evalsuper: int;

isalpha(c: int): int
{
	return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
		c == '_' || c == '$';
}

isdigit(c: int): int
{
	return c >= '0' && c <= '9';
}

isalnum(c: int): int
{
	return isalpha(c) || isdigit(c);
}

puttok(k: int, s: string, iv: int, rv: real, nl: int)
{
	na := array[ntok + 1] of Tok;
	for(i := 0; i < ntok; i++)
		na[i] = toks[i];
	na[ntok].k = k;
	na[ntok].s = s;
	na[ntok].iv = iv;
	na[ntok].rv = rv;
	na[ntok].nl = nl;
	toks = na;
	ntok++;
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

lex(src: string): string
{
	toks = nil;
	ntok = 0;
	srcs = src;
	i := 0;
	nl := 0;
	bol := 1;
	n := len src;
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
			while(i < n && src[i] != '\n')
				i++;
			continue;
		}
		if(c == '-' && bol != 0 && haspre(i, "-->")){
			while(i < n && src[i] != '\n')
				i++;
			continue;
		}
		bol = 0;
		if(c == '/' && haspre(i, "//")){
			while(i < n && src[i] != '\n')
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
		if(isalpha(c)){
			st := i;
			i++;
			while(i < n && isalnum(src[i]))
				i++;
			puttok(TK_ID, src[st:i], 0, 0.0, nl);
			nl = 0;
			continue;
		}
		if(isdigit(c) || (c == '.' && i + 1 < n && isdigit(src[i+1]))){
			st := i;
			ishex := 0;
			if(c == '0' && i + 1 < n && (src[i+1] == 'x' || src[i+1] == 'X')){
				ishex = 1;
				i += 2;
				while(i < n && hexval(src[i]) >= 0)
					i++;
			}else if(c == '0' && i + 1 < n && (src[i+1] == 'b' || src[i+1] == 'B')){
				i += 2;
				while(i < n && (src[i] == '0' || src[i] == '1'))
					i++;
			}else if(c == '0' && i + 1 < n && (src[i+1] == 'o' || src[i+1] == 'O')){
				i += 2;
				while(i < n && src[i] >= '0' && src[i] <= '7')
					i++;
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
				puttok(TK_BIG, txt, 0, 0.0, nl);
				nl = 0;
				continue;
			}
			(iv, rv) := numvaltxt(txt, ishex);
			puttok(TK_NUM, txt, iv, rv, nl);
			nl = 0;
			continue;
		}
		if(c == '"' || c == '\''){
			q := c;
			i++;
			out := "";
			while(i < n && src[i] != q){
				ch := src[i];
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
					else if(e == 'x'){
						h1 := 0; h2 := 0;
						if(i + 2 < n){ h1 = hexval(src[i+1]); h2 = hexval(src[i+2]); }
						if(h1 >= 0 && h2 >= 0){
							out += sys->sprint("%c", h1 * 16 + h2);
							i += 2;
						}
					}else if(e == 'u'){
						h := 0; k := 1; ok := 0;
						if(i + 1 < n && src[i+1] == '{'){
							k = 2;
							while(i + k < n && src[i+k] != '}'){
								hv := hexval(src[i+k]);
								if(hv < 0) break;
								h = h * 16 + hv;
								k++;
								ok = 1;
							}
							if(ok && i + k < n && src[i+k] == '}'){
								out += sys->sprint("%c", h);
								i += k;
							}
						}else{
							ok = 1;
							for(j := 0; j < 4; j++){
								hv := 0;
								if(i + 1 + j < n) hv = hexval(src[i+1+j]);
								if(hv < 0){ ok = 0; break; }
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
			if(i < n) i++;
			puttok(TK_STR, out, 0, 0.0, nl);
			nl = 0;
			continue;
		}
		# punctuators, longest first
		pl := array[] of {
			">>>=", "===", "!==", "**=", "<<=", ">>=", "&&=", "||=", "??=",
			"...", ">>>", "=>", "==", "!=", "<=", ">=", "&&", "||", "??",
			"++", "--", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=",
			"**", "<<", ">>", "?.",
			"{", "}", "(", ")", "[", "]", ";", ",", "<", ">", "+", "-",
			"*", "/", "%", "&", "|", "^", "!", "~", "?", ":", "=", ".", "#"
		};
		got := 0;
		for(pi := 0; pi < len pl; pi++){
			if(haspre(i, pl[pi])){
				puttok(TK_PUNC, pl[pi], 0, 0.0, nl);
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
	puttok(TK_EOF, "", 0, 0.0, nl);
	return "";
}

numvaltxt(txt: string, ishex: int): (int, real)
{
	i := 0;
	if(ishex){
		v := 0;
		for(; i < len txt; i++){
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

# ---------------- parser ----------------

cur(): Tok
{
	if(tp >= ntok || tp < 0)
		return toks[ntok - 1];
	return toks[tp];
}

tokis(k: int, s: string): int
{
	if(tp < 0)
		return 0;
	if(tp >= ntok) return 0;
	t := toks[tp];
	return t.k == k && t.s == s;
}

punc(s: string): int
{
	return tokis(TK_PUNC, s);
}

ideq(s: string): int
{
	return tokis(TK_ID, s);
}

adv(): ref Tok
{
	t := ref toks[tp];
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
	if(s == "var" || s == "void" || s == "while" || s == "with" ||
	   s == "yield")
		return 1;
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
		t := toks[tp];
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
	while(tp < ntok && toks[tp].k != TK_EOF){
		s := parseStatement();
		if(perr != "") return n;
		if(s != nil){
			n.kids = listadd(n.kids, n.n, s);
			n.n++;
		}
	}
	return n;
}

parseBlock(): ref Node
{
	sv := noin;
	noin = 0;
	n := mknode(NK_BLOCK);
	expectp("{");
	while(perr == "" && tp < ntok && !punc("}")){
		s := parseStatement();
		if(s != nil){
			n.kids = listadd(n.kids, n.n, s);
			n.n++;
		}
	}
	expectp("}");
	noin = sv;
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
		if(t.s == "var" || t.s == "let" || t.s == "const")
			return parseVar(t.s);
		if(t.s == "function")
			return parseFunctionDecl();
		if(t.s == "if")
			return parseIf();
		if(t.s == "while")
			return parseWhile();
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
		   toks[tp+1].k == TK_ID){
			cn := parseClass();
			d := mknode(NK_CLASSDECL);
			d.s = cn.s;
			d.a = cn;
			return d;
		}
		# label?
		if(tp + 1 < ntok && toks[tp+1].k == TK_PUNC && toks[tp+1].s == ":"){
			lab := t.s;
			tp += 2;
			body := parseStatement();
			n := mknode(NK_LABEL);
			n.s = lab;
			n.a = body;
			return n;
		}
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

parseFunctionDecl(): ref Node
{
	tp++;
	name := expectid();
	if(kwd(name))
		perr = "SyntaxError: reserved word as identifier";
	expectp("(");
	(nil2, params) := parseParams();
	body := parseBlock();
	fnode := mknode(NK_FUNC);
	fnode.s = name;
	fnode.kids = params;
	fnode.n = len params;
	fnode.a = body;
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
		if(punc("...")){
			tp++;
			# rest parameter is not represented specially yet
		}
		name := expectid();
		if(perr != "") break;
		if(kwd(name))
			perr = "SyntaxError: reserved word as identifier";
		params = listadd(params, np, mkid(name));
		np++;
		if(!eatp(","))
			break;
	}
	expectp(")");
	return (nil, params);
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
			nm = toks[tp+1].s;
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
			nm = toks[tp+1].s;
		if(nm != "(" && nm != "=" && nm != ";"){
			tp++;
			asyncf = 1;
		}
	}
	if(ideq("get") || ideq("set")){
		nm := "";
		if(tp + 1 < ntok)
			nm = toks[tp+1].s;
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
			e.s = t.s;
			tp++;
		}else{
			perr = "expected class element name";
			return nil;
		}
	}
	if(punc("(")){
		expectp("(");
		(nil3, params) := parseParams();
		body := parseBlock();
		mfn := mknode(NK_FUNC);
		mfn.s = e.s;
		mfn.kids = params;
		mfn.n = len params;
		mfn.a = body;
		e.b = mfn;
	}else{
		e.iv = e.iv | CE_FIELD;
		if(eatp("="))
			e.b = parseAssign();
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
	classdepth--;
	return n;
}

parseIf(): ref Node
{
	tp++;
	expectp("(");
	n := mknode(NK_IF);
	n.a = parseExpr();
	expectp(")");
	n.b = parseStatement();
	if(ideq("else")){
		tp++;
		n.c = parseStatement();
	}
	return n;
}

parseWhile(): ref Node
{
	tp++;
	expectp("(");
	n := mknode(NK_WHILE);
	n.a = parseExpr();
	expectp(")");
	n.b = parseStatement();
	return n;
}

parseDoWhile(): ref Node
{
	tp++;
	n := mknode(NK_DOWHILE);
	n.b = parseStatement();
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
		tp++;
	}else if(ideq("var") || ideq("let") || ideq("const")){
		# parse a single declarator but keep it as a declaration node
		k := cur().s;
		tp++;
		noin = 1;
		hasinit := 0;
		vn := mknode(NK_VAR);
		vn.s = k;
		vn.kids = nil;
		vn.n = 0;
		for(;;){
			name := expectid();
			if(kwd(name))
				perr = "SyntaxError: reserved word as identifier";
			d := mknode(NK_DECL);
			d.s = name;
			d.a = mkid(name);
			if(eatp("=")){
				d.b = parseAssign();
				hasinit = 1;
			}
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
			n.d = parseStatement();
			n.s = op;
			n.k = NK_FORIN;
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
			n.d = parseStatement();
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
	n.d = parseStatement();
	return n;
}

parseReturn(): ref Node
{
	tp++;
	n := mknode(NK_RETURN);
	if(!punc(";") && !punc("}") && toks[tp].k != TK_EOF && toks[tp].nl == 0)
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
			n.s = expectid();
			if(kwd(n.s))
				perr = "SyntaxError: reserved word as identifier";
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
			s := parseStatement();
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
		if(toks[tp].nl != 0)
			perr = "SyntaxError: line terminator before =>";
		tp++;
		params: array of ref Node = nil;
		if(left.k != NK_IDENT){
			perr = "invalid arrow parameter";
			return left;
		}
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
	left := parseUnary();
	if(left == nil) return nil;
	for(;;){
		if(cur().k != TK_PUNC && cur().k != TK_ID) break;
		op := cur().s;
		if(op == "in" && noin != 0) break;
		p := prec(op);
		if(p < minp || p == 0) break;
		tp++;
		right: ref Node;
		if(op == "**")
			right = parseBinary(p);
		else
			right = parseBinary(p + 1);
		if(op == "in"){
			if(isprivident(left) == 0 &&
			   hasprivident(left) != 0)
				perr = "SyntaxError: invalid private name use";
			if(hasprivident(right) != 0)
				perr = "SyntaxError: invalid private name use";
		}else if(hasprivident(left) != 0 ||
			 hasprivident(right) != 0)
			perr = "SyntaxError: invalid private name use";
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
	if(t.k == TK_ID && (t.s == "typeof" || t.s == "void" || t.s == "delete")){
		op := t.s;
		tp++;
		n := mknode(NK_UN);
		n.s = op;
		n.a = parseUnary();
		return n;
	}
	if(t.k == TK_ID && t.s == "new"){
		tp++;
		if(punc(".") && tp + 1 < ntok && toks[tp+1].s == "target"){
			if((evallow & 16r40) == 0)
				perr = "SyntaxError: new.target not allowed";
			tp += 2;
			return mknode(NK_NEWTARGET);
		}
		n := mknode(NK_NEW);
		n.a = parseUnary();
		# if parseUnary already consumed a call, fold it
		if(n.a != nil && n.a.k == NK_CALL){
			n.a = n.a.a;
			n.kids = n.a.kids;
			n.n = n.a.n;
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
		if(punc(".") || punc("?.")){
			tp++;
			if(punc("#")){
				if(classdepth == 0)
					perr = "SyntaxError: private name outside class";
				tp++;
				nm := expectid();
				n := mknode(NK_PRIVMEMBER);
				n.a = e;
				n.s = "#" + nm;
				e = n;
				continue;
			}
			name := expectid();
			n := mknode(NK_MEMBER);
			n.a = e;
			n.s = name;
			e = n;
			continue;
		}
		if(punc("[")){
			tp++;
			n := mknode(NK_INDEX);
			n.a = e;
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
			n.kids = nil;
			n.n = 0;
			spc := noin;
			noin = 0;
			while(perr == "" && tp < ntok && !punc(")")){
				if(punc("...")){
					tp++;
				}
				arg := parseAssign();
				n.kids = listadd(n.kids, n.n, arg);
				n.n++;
				if(!eatp(",")) break;
			}
			expectp(")");
			noin = spc;
			e = n;
			continue;
		}
		if((punc("++") || punc("--")) && toks[tp].nl == 0){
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

parsePrimary(): ref Node
{
	t := cur();
	if(t.k == TK_NUM){
		tp++;
		return mknum(t.iv, t.rv);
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
		return mkstrn(t.s);
	}
	if(t.k == TK_ID){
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
		if(t.s == "function"){
			tp++;
			name := "";
			if(cur().k == TK_ID){
				name = cur().s;
				tp++;
			}
			expectp("(");
			(nil2, params) := parseParams();
			body := parseBlock();
			n := mknode(NK_FUNC);
			n.s = name;
			n.kids = params;
			n.n = len params;
			n.a = body;
			return n;
		}
		if(t.s == "arguments" && evalinit != 0)
			perr = "SyntaxError: arguments not allowed here";
		tp++;
		return mkid(t.s);
	}
	if(punc("#")){
		if(classdepth == 0)
			perr = "SyntaxError: private name outside class";
		tp++;
		nm := expectid();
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
		tp++;
		params: array of ref Node = nil;
		np := 0;
		ok := 1;
		while(tp < ntok && !punc(")")){
			if(cur().k != TK_ID){
				ok = 0;
				break;
			}
			params = listadd(params, np, mkid(cur().s));
			np++;
			tp++;
			if(punc(",")){
				tp++;
				continue;
			}
			break;
		}
		if(ok && tp < ntok && punc(")")){
			tp++;
			if(punc("=>")){
				if(toks[tp].nl != 0)
					perr = "SyntaxError: line terminator before =>";
				tp++;
				isexpr := 1;
				body: ref Node;
				if(punc("{")){
					isexpr = 0;
					body = parseBlock();
				}else
					body = parseAssign();
				return mkarrow(params, np, body, isexpr);
			}
		}
		tp = save;
		perr = savd;
		tp++;
		snp := noin;
		noin = 0;
		e := parseExpr();
		noin = snp;
		expectp(")");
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
			e := parseAssign();
			n.kids = listadd(n.kids, n.n, e);
			n.n++;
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
		while(perr == "" && tp < ntok && !punc("}")){
			key := "";
			if(cur().k == TK_ID || cur().k == TK_STR || cur().k == TK_NUM){
				key = cur().s;
				tp++;
			}else{
				perr = "expected property name";
				break;
			}
			p := mknode(NK_PROP);
			p.s = key;
			if(eatp(":"))
				p.a = parseAssign();
			else{
				p.a = mkid(key);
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
	t0:	int;
	t1:	int;
	t2:	int;
	ctrls:	array of Ctrl;
	nctrl:	int;
	retloc:	int;
	blockdepth:	int;
	lexnames:	array of string;
	nlex:	int;
	err:	string;
	lits:	array of ref Node;
	nlit:	int;
	pnames:	array of string;
	pkinds:	array of int;
	np:	int;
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
	c.t0 = addvar(c, " <t0>");
	c.t1 = addvar(c, " <t1>");
	c.t2 = addvar(c, " <t2>");
	c.ctrls = nil;
	c.nctrl = 0;
	c.retloc = -1;
	c.blockdepth = 0;
	c.lexnames = nil;
	c.nlex = 0;
	c.pnames = nil;
	c.pkinds = nil;
	c.np = 0;
	c.err = "";
	return c;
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
resolve(c: ref CC, name: string): (int, int)
{
	for(i := 0; i < c.nparam; i++)
		if(c.params[i] == name)
			return (1, i);
	for(i = 0; i < c.nvar; i++)
		if(c.vars[i] == name)
			return (2, i);
	for(i = 0; i < c.ncl; i++)
		if(c.clos[i] == name)
			return (3, c.closidx[i]);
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

addclose(c: ref CC, name: string, idx: int, isarg: int): int
{
	for(i := 0; i < c.ncl; i++)
		if(c.clos[i] == name)
			return c.closidx[i];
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
		for(i := 0; i < n.n; i++)
			if(n.kids[i] != nil){
				addvar(c, n.kids[i].s);
				if(n.s != "var")
					marklex(c, n.kids[i].s);
			}
	NK_FUNCDECL =>
		addvar(c, n.s);
	NK_CLASSDECL =>
		addvar(c, n.s);
		marklex(c, n.s);
	NK_BLOCK or NK_PROGRAM =>
		for(i := 0; i < n.n; i++)
			collectDecls(c, n.kids[i]);
	NK_IF =>
		collectDecls(c, n.b);
		collectDecls(c, n.c);
	NK_WHILE or NK_DOWHILE =>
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

# private-name kind: 1 field, 2 method, 3 getter, 4 setter
pkind(c: ref CC, name: string): int
{
	for(q := c; q != nil; q = q.parent)
		for(i := 0; i < q.np; i++)
			if(q.pnames[i] == name)
				return q.pkinds[i];
	return 0;
}

addpname(c: ref CC, name: string, kind: int)
{
	for(i := 0; i < c.np; i++)
		if(c.pnames[i] == name){
			c.pkinds[i] = kind;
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
	c.ctrls = na;
	c.nctrl++;
}

ctrlbrk(c: ref CC)
{
	if(c.nctrl <= 0){
		c.err = "SyntaxError: illegal break statement";
		return;
	}
	pos := emitjump(c, "goto");
	k := c.nctrl - 1;
	na := array[c.ctrls[k].nbp + 1] of int;
	for(i := 0; i < c.ctrls[k].nbp; i++)
		na[i] = c.ctrls[k].bps[i];
	na[c.ctrls[k].nbp] = pos;
	c.ctrls[k].bps = na;
	c.ctrls[k].nbp++;
}

ctrlcont(c: ref CC)
{
	ok := 0;
	for(k := c.nctrl - 1; k >= 0; k--)
		if(c.ctrls[k].isloop != 0){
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
	if(c.direct == 0)
		return;
	emitopatom(c, "get_var", atomid(rc, "__dyndef"));
	pushstr(c, name);
	loadName(c, name);
	emitop(c, "call2");
	emitop(c, "drop");
}

genStmts(c: ref CC, n: ref Node)
{
	if(n == nil) return;
	for(i := 0; i < n.n && c.err == ""; i++)
		gen(c, n.kids[i]);
}

gen(c: ref CC, n: ref Node)
{
	if(n == nil || c.err != "") return;
	case n.k {
	NK_PROGRAM =>
		genStmts(c, n);
	NK_BLOCK =>
		c.blockdepth++;
		genStmts(c, n);
		c.blockdepth--;
	NK_EMPTY =>
		;
	NK_VAR =>
		for(i := 0; i < n.n; i++){
			d := n.kids[i];
			if(d.b != nil){
				genExpr(c, d.b);
				storeName(c, d.s, 0);
				if(n.s == "var")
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
		storeName(c, n.s, 0);
		if(c.blockdepth == 0)
			emitdynset(c, n.s);
	NK_CLASSDECL =>
		genExpr(c, n.a);
		storeName(c, n.s, 0);
	NK_IF =>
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
		top := c.ncode;
		ctrlpush(c, 1);
		genExpr(c, n.a);
		jf := emitjump(c, "if_false");
		gen(c, n.b);
		emitjumpback(c, "goto", top);
		patch(c, jf);
		ctrlpop(c);
	NK_DOWHILE =>
		top := c.ncode;
		ctrlpush(c, 1);
		gen(c, n.b);
		genExpr(c, n.a);
		emitjumpback(c, "if_true", top);
		ctrlpop(c);
	NK_FOR =>
		if(n.a != nil) gen(c, n.a);
		top := c.ncode;
		ctrlpush(c, 1);
		jf := -1;
		if(n.b != nil){
			genExpr(c, n.b);
			jf = emitjump(c, "if_false");
		}
		gen(c, n.d);
		c.ctrls[c.nctrl-1].ctarget = c.ncode;
		if(n.c != nil) genExpr(c, n.c);
		emitjumpback(c, "goto", top);
		if(jf >= 0) patch(c, jf);
		ctrlpop(c);
	NK_FORIN =>
		genForIn(c, n);
	NK_RETURN =>
		if(n.a != nil) genExpr(c, n.a);
		else emitop(c, "undefined");
		emitop(c, "return");
	NK_BREAK =>
		ctrlbrk(c);
	NK_CONTINUE =>
		ctrlcont(c);
	NK_THROW =>
		genExpr(c, n.a);
		emitop(c, "throw");
	NK_TRY =>
		genTry(c, n);
	NK_SWITCH =>
		genSwitch(c, n);
	NK_LABEL =>
		gen(c, n.a);
	NK_SEQ =>
		for(i := 0; i < n.n; i++){
			gen(c, n.kids[i]);
			if(i + 1 < n.n) emitop(c, "drop");
		}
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
			emitop(c, "push_bigint_i32");
			emit32(c, 0);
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
	NK_NEWTARGET =>
		emitop(c, "special_object");
		emitb(c, 3);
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
		genExpr(c, n.a);
		if(pk == 1){
			loadName(c, n.s);
			emitop(c, "get_private_field");
		}else if(pk == 2){
			loadName(c, n.s);
			emitop(c, "check_brand");
			emitop(c, "nip");
		}else{
			c.err = "unsupported private member";
		}
	NK_ARROW =>
		fv := genFunc(c, n);
		cp := addcp(c, fv);
		emitop(c, "fclosure");
		emit32(c, cp);
	NK_ARRAY =>
		for(i := 0; i < n.n; i++){
			if(n.kids[i] == nil)
				emitop(c, "undefined");
			else
				genExpr(c, n.kids[i]);
		}
		emitop(c, "array_from");
		emit16(c, n.n);
	NK_OBJECT =>
		emitop(c, "object");
		for(i := 0; i < n.n; i++){
			p := n.kids[i];
			genExpr(c, p.a);
			emitopatom(c, "define_field", atomid(rc, p.s));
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
	NK_BIN =>
		if(n.s == "&&" || n.s == "||" || n.s == "??"){
			genLogical(c, n);
			return;
		}
		if(n.s == "in" && n.a != nil && n.a.k == NK_IDENT &&
		   len n.a.s > 0 && n.a.s[0] == '#'){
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
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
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
		if(keep != 0)
			getloc(c, c.t0);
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
		emitHome(c);
		return;
	}
	if(has_evalhome != 0){
		pushconstv(c, evalhomev);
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
	c.err = "SyntaxError: super call not allowed";
}

genCall(c: ref CC, n: ref Node)
{
	if(n.a != nil && n.a.k == NK_SUPER){
		if((evallow & 16r80) == 0){
			c.err = "SyntaxError: super call not allowed";
			return;
		}
		emitSuperCtor(c);
		emitop(c, "special_object");
		emitb(c, 3);
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_constructor");
		emit16(c, n.n);
		emitop(c, "put_loc_check_init");
		emit16(c, locslot(c, "this"));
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
		genExpr(c, n.a.a);
		if(pk == 1){
			emitop(c, "dup");
			loadName(c, n.a.s);
			emitop(c, "get_private_field");
		}else if(pk == 2){
			loadName(c, n.a.s);
			emitop(c, "check_brand");
		}else{
			c.err = "unsupported private call";
		}
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
		return;
	}
	if(n.a != nil && n.a.k == NK_IDENT && n.a.s == "eval"){
		(k, idx) := resolve(c, "eval");
		if(k == 0 || k == 4){
			emitopatom(c, "get_var", atomid(rc, "__directeval"));
			for(i := 0; i < n.n; i++)
				genExpr(c, n.kids[i]);
			emitop(c, "call");
			emit16(c, n.n);
			return;
		}
	}
	if(n.a != nil && n.a.k == NK_MEMBER){
		genExpr(c, n.a.a);
		emitop(c, "dup");
		emitopatom(c, "get_field2", atomid(rc, n.a.s));
		for(i := 0; i < n.n; i++)
			genExpr(c, n.kids[i]);
		emitop(c, "call_method");
		emit16(c, n.n);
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
			(k, idx) := resolve(c, n.a.s);
			if(k == 4)
				emitopatom(c, "get_var_undef", atomid(rc, n.a.s));
			else
				loadName(c, n.a.s);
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
			storeName(c, t.s, 1);
		}else{
			if(n.s == "++") emitop(c, "post_inc");
			else emitop(c, "post_dec");
			# stack: old new
			storeName(c, t.s, 0);	# stores new, pops it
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

genAssign(c: ref CC, n: ref Node)
{
	t := n.a;
	if(t != nil && t.k == NK_PRIVMEMBER){
		genExpr(c, t.a);
		putloc(c, c.t0);
		genExpr(c, n.b);
		putloc(c, c.t1);
		getloc(c, c.t0);
		getloc(c, c.t1);
		loadName(c, t.s);
		emitop(c, "put_private_field");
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
		getloc(c, c.t1);
		emitop(c, "put_super_value");
		getloc(c, c.t1);
		return;
	}
	if(t != nil && t.k == NK_IDENT){
		if(n.s == "="){
			genExpr(c, n.b);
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
	genExpr(c, n.b);
	isof := n.s == "of";
	if(isof)
		emitop(c, "for_of_start");
	else
		emitop(c, "for_in_start");
	jnext := emitjump(c, "goto");
	bodytop := c.ncode;
	tgt := n.a;
	if(tgt != nil && tgt.k == NK_VAR && tgt.n >= 1)
		storeName(c, tgt.kids[0].s, 0);
	else if(tgt != nil && tgt.k == NK_IDENT)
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
	lnext := c.ncode;
	if(c.nctrl > 0)
		c.ctrls[c.nctrl - 1].ctarget = lnext;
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
}


genTry(c: ref CC, n: ref Node)
{
	# try/catch uses the VM's catch opcodes; implement a simple version
	emitop(c, "catch");
	pos := c.ncode;
	emit32(c, 0);
	gen(c, n.a);
	emitop(c, "nip_catch");
	jend := emitjump(c, "goto");
	patch(c, pos);
	if(n.b != nil){
		# exception value is on the stack
		if(n.s != "") storeName(c, n.s, 0);
		else emitop(c, "drop");
		gen(c, n.b);
	}
	if(n.c != nil) gen(c, n.c);
	patch(c, jend);
}

genSwitch(c: ref CC, n: ref Node)
{
	genExpr(c, n.a);
	putloc(c, c.t0);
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
			gen(c, cs.kids[j]);
	}
	c.blockdepth--;
	if(defidx >= 0)
		patchto(c, nomatch, defstart);
	else
		patch(c, nomatch);
	ctrlpop(c);
}


genFunc(c: ref CC, n: ref Node): JsRead->V
{
	oldev := evallow;
	if(n.k != NK_ARROW)
		evallow = evallow | 16r40 | 16r200;
	fc := ccnew(c);
	fc.direct = c.direct;
	isarrow := 0;
	if(n.k == NK_ARROW){
		fc.isarrow = 1;
		isarrow = 1;
	}
	for(i := 0; i < n.n; i++)
		addparam(fc, n.kids[i].s);
	body := n.a;
	isexpr := isarrow != 0 && n.s == "expr";
	if(!isexpr)
		collectDecls(fc, body);
	for(i = 0; i < fc.nlex; i++){
		emitopatom(fc, "get_var", atomid(rc, "__tdz"));
		putloc(fc, addvar(fc, fc.lexnames[i]));
	}
	if(isarrow == 0){
		argidx := addvar(fc, "arguments");
		emitop(fc, "special_object");
		emitb(fc, 1);
		putloc(fc, argidx);
		thisidx := addvar(fc, "this");
		emitop(fc, "push_this");
		putloc(fc, thisidx);
	}
	if(isexpr){
		genExpr(fc, body);
		emitop(fc, "return");
	}else{
		genStmts(fc, body);
		emitop(fc, "undefined");
		emitop(fc, "return");
	}
	evallow = oldev;
	if(fc.err != "" && c.err == "")
		c.err = fc.err;
	f := buildfunc(fc, n.s);
	fv: JsRead->V;
	fv.tag = JsRead->VFUNC;
	fv.f = f;
	return fv;
}

buildfunc(c: ref CC, name: string): ref JsRead->Func
{
	f := ref JsRead->Func;
	f.name = name;
	f.flags = 0;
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
	for(i = 0; i < c.nvar; i++)
		fl[c.nparam + i].name = c.vars[i];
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
		emitop(fc, "check_ctor");
	}
	if(kind == 0){
		# method: initialize the home object local
		h := addvar(fc, " <home>");
		emitop(fc, "special_object");
		emitb(fc, 4);
		putloc(fc, h);
	}
	if(kind == 1 && fivar >= 0){
		loadName(fc, " <fields>");
		emitop(fc, "dup");
		jf0 := emitjump(fc, "if_false");
		emitop(fc, "push_this");
		emitop(fc, "swap");
		emitop(fc, "call_method");
		emit16(fc, 0);
		emitop(fc, "drop");
		patch(fc, jf0);
	}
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
	}
	if(body != nil)
		genStmts(fc, body);
	if(kind != 2 && fivar >= 0){
		loadName(fc, " <fields>");
		emitop(fc, "dup");
		jf1 := emitjump(fc, "if_false");
		emitop(fc, "push_this");
		emitop(fc, "swap");
		emitop(fc, "call_method");
		emit16(fc, 0);
		emitop(fc, "drop");
		patch(fc, jf1);
	}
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
	hasifield := 0;
	hasstatic := 0;
	ctoridx := -1;
	for(i := 0; i < n.n; i++){
		e := n.kids[i];
		if((e.iv & CE_PRIVATE) != 0)
			haspriv = 1;
		if((e.iv & CE_STATIC) != 0)
			hasstatic = 1;
		if((e.iv & CE_FIELD) != 0 && (e.iv & CE_STATIC) == 0)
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
				pk = 3;
			else
				pk = 4;
		}
		emitopatom(c, "private_symbol", atomid(rc, e.s));
		vi := addvar(c, e.s);
		putloc(c, vi);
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
	if(haspriv != 0){
		emitop(c, "dup");
		emitop(c, "null");
		emitop(c, "swap");
		emitop(c, "add_brand");
	}
	# instance elements
	for(i = 0; i < n.n; i++){
		e := n.kids[i];
		if((e.iv & CE_STATIC) != 0)
			continue;
		if((e.iv & CE_FIELD) != 0 || (e.iv & CE_SBLOCK) != 0)
			continue;
		if((e.iv & CE_PRIVATE) != 0){
			mv := genClassFunc(c, e.b, 0, -1);
			pushfunc(c, mv);
			emitop(c, "set_home_object");
			emitopatom(c, "set_name", atomid(rc, e.s));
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
		fv := genFieldsFunc(c, n.kids, 0, haspriv);
		pushfunc(c, fv);
		emitop(c, "set_home_object");
		putloc(c, fivar);
	}
	# static side
	if(hasstatic != 0){
		emitop(c, "swap");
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
				emitopatom(c, "set_name", atomid(rc, e.s));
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
	evalinit = 0;
	has_evalhome = 0;
	has_evalsuper = 0;
	if(mode == 1 && parent != nil){
		evallow = parent.flags;
		if((parent.flags & 16r200) == 0)
			evalinit = 1;
		for(pi := 0; pi < len parent.props; pi++){
			if(parent.props[pi].name == "@@home"){
				evalhomev = parent.props[pi].val;
				has_evalhome = 1;
			}else if(parent.props[pi].name == "@@super"){
				evalsuperv = parent.props[pi].val;
				has_evalsuper = 1;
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
	c := ccnew(nil);
	c.strict = st;
	c.direct = mode;
	collectDecls(c, prog);
	thisidx0 := addvar(c, "this");
	emitop(c, "push_this");
	putloc(c, thisidx0);
	for(i := 0; i < c.nlex; i++){
		emitopatom(c, "get_var", atomid(rc, "__tdz"));
		putloc(c, addvar(c, c.lexnames[i]));
	}
	# eval completion value lives in a scratch local
	retv := addvar(c, " <ret>");
	c.retloc = retv;
	gen(c, prog);
	if(c.err != "")
		return (nil, c.err);
	getloc(c, retv);
	emitop(c, "return");
	f := buildfunc(c, "<eval>");
	return (f, "");
}
