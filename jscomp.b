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
NK_CASE, NK_LABEL: con iota;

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
	n := len src;
	while(i < n){
		c := src[i];
		if(c == '\n' || c == '\r'){
			nl = 1;
			i++;
			continue;
		}
		if(c == ' ' || c == '\t' || c == '\f' || c == 11){
			i++;
			continue;
		}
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
	return toks[tp];
}

tokis(k: int, s: string): int
{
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
		params = listadd(params, np, mkid(name));
		np++;
		if(!eatp(","))
			break;
	}
	expectp(")");
	return (nil, params);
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
	tp++;
	expectp("(");
	n := mknode(NK_FOR);
	if(punc(";")){
		tp++;
	}else if(ideq("var") || ideq("let") || ideq("const")){
		# parse a single declarator but keep it as a declaration node
		k := cur().s;
		tp++;
		vn := mknode(NK_VAR);
		vn.s = k;
		vn.kids = nil;
		vn.n = 0;
		for(;;){
			name := expectid();
			d := mknode(NK_DECL);
			d.s = name;
			d.a = mkid(name);
			if(eatp("="))
				d.b = parseAssign();
			vn.kids = listadd(vn.kids, vn.n, d);
			vn.n++;
			if(!eatp(",")) break;
		}
		n.a = vn;
		if(ideq("in") || ideq("of")){
			op := cur().s;
			tp++;
			n.b = parseExpr();
			expectp(")");
			n.d = parseStatement();
			n.s = op;
			n.k = NK_FORIN;
			return n;
		}
	}else{
		e := parseExpr();
		if(ideq("in") || ideq("of")){
			op := cur().s;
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

parseAssign(): ref Node
{
	left := parseConditional();
	if(left == nil || perr != "") return left;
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

parseBinary(minp: int): ref Node
{
	left := parseUnary();
	if(left == nil) return nil;
	for(;;){
		if(cur().k != TK_PUNC && cur().k != TK_ID) break;
		op := cur().s;
		p := prec(op);
		if(p < minp || p == 0) break;
		tp++;
		right: ref Node;
		if(op == "**")
			right = parseBinary(p);
		else
			right = parseBinary(p + 1);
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
			n.b = parseExpr();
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
		tp++;
		return mkid(t.s);
	}
	if(punc("(")){
		tp++;
		e := parseExpr();
		expectp(")");
		return e;
	}
	if(punc("[")){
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
		return n;
	}
	if(punc("{")){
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
		return n;
	}
	perr = "expected expression";
	return nil;
}

# ---------------- bytecode emitter ----------------

# opcode lookup by name
opnum(name: string): int
{
	for(i := 0; i < 248; i++)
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
	c.t0 = addvar(c, " <t0>");
	c.t1 = addvar(c, " <t1>");
	c.t2 = addvar(c, " <t2>");
	c.ctrls = nil;
	c.nctrl = 0;
	c.retloc = -1;
	c.blockdepth = 0;
	c.lexnames = nil;
	c.nlex = 0;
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
	NK_THIS => emitop(c, "push_this");
	NK_IDENT =>
		loadName(c, n.s);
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
		genExpr(c, n.a);
		emitopatom(c, "get_field", atomid(rc, n.s));
	NK_INDEX =>
		genExpr(c, n.a);
		genExpr(c, n.b);
		emitop(c, "get_array_el");
	NK_CALL =>
		genCall(c, n);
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

genCall(c: ref CC, n: ref Node)
{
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
	if(n.s == "typeof" && n.a != nil && n.a.k == NK_IDENT){
		(k, idx) := resolve(c, n.a.s);
		if(k == 4)
			emitopatom(c, "get_var_undef", atomid(rc, n.a.s));
		else
			loadName(c, n.a.s);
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
	if(n.s == "of"){
		if(n.a != nil && n.a.k == NK_VAR){
			d := n.a.kids[0];
			genExpr(c, n.b);
			emitop(c, "for_of_start");
			# the VM's for-of loop protocol is more complex; unsupported here
			c.err = "for-of in eval is not supported yet";
			return;
		}
	}
	c.err = "for-in/of in eval is not supported yet";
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
	fc := ccnew(c);
	fc.direct = c.direct;
	for(i := 0; i < n.n; i++)
		addparam(fc, n.kids[i].s);
	body := n.a;
	collectDecls(fc, body);
	for(i = 0; i < fc.nlex; i++){
		emitopatom(fc, "get_var", atomid(rc, "__tdz"));
		putloc(fc, addvar(fc, fc.lexnames[i]));
	}
	argidx := addvar(fc, "arguments");
	emitop(fc, "special_object");
	emitb(fc, 1);
	putloc(fc, argidx);
	genStmts(fc, body);
	emitop(fc, "undefined");
	emitop(fc, "return");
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
	return (buildfunc(c, "<eval>"), "");
}
