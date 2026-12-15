implement JsRead;

# Decode a QuickJS bytecode blob into the value/function tree.
include "sys.m";
	sys: Sys;
include "jsread.m";
include "jsmeta.m";
	meta: JsMeta;

TNULL:		con 1;
TUNDEF:		con 2;
TBOOLF:		con 3;
TBOOLT:		con 4;
TINT:		con 5;
TFLOAT:		con 6;
TSTRING:	con 7;
TOBJECT:	con 8;
TARRAY:		con 9;
TBIG:		con 10;
TTEMPLATE:	con 11;
TFUNC:		con 12;
TMODULE:	con 13;
TTYPED:		con 14;
TBUFFER:	con 15;
TSAB:		con 16;
TDATE:		con 17;
TOBJVALUE:	con 18;
TREF:		con 19;

# value tags in the reader

loadmeta(): int
{
	if(sys == nil)
		sys = load Sys Sys->PATH;
	if(meta != nil)
		return 0;
	meta = load JsMeta JsMeta->PATH;
	if(meta == nil)
		return -1;
	meta->init();
	return 0;
}

fail(r: ref R, why: string)
{
	if(r.bad == "")
		r.bad = why;
}

u8(r: ref R): int
{
	if(r.p < 0 || r.p >= len r.d){
		fail(r, "eof");
		return 0;
	}
	return int r.d[r.p++];
}

u16(r: ref R): int
{
	return u8(r) | (u8(r) << 8);
}

u32(r: ref R): int
{
	return u8(r) | (u8(r) << 8) | (u8(r) << 16) | (u8(r) << 24);
}

u64(r: ref R): big
{
	b := big 0;
	for(i := 0; i < 8; i++)
		b |= big u8(r) << (8 * i);
	return b;
}

leb(r: ref R): int
{
	v := 0;
	shift := 0;
	for(;;){
		c := u8(r);
		v |= (c & 16r7F) << shift;
		if((c & 16r80) == 0)
			break;
		shift += 7;
		if(shift > 28){
			fail(r, "leb overflow");
			break;
		}
	}
	return v;
}

# QuickJS encodes signed values as zigzag LEB128, not sign-extended
sleb(r: ref R): int
{
	val := leb(r);
	return (val >> 1) ^ -(val & 1);
}

utf8(u: int, b: array of byte, k: int): int
{
	if(u < 16r80){
		b[k++] = byte u;
	}else if(u < 16r800){
		b[k++] = byte (16rC0 | (u >> 6));
		b[k++] = byte (16r80 | (u & 16r3F));
	}else if(u < 16r10000){
		b[k++] = byte (16rE0 | (u >> 12));
		b[k++] = byte (16r80 | ((u >> 6) & 16r3F));
		b[k++] = byte (16r80 | (u & 16r3F));
	}else{
		b[k++] = byte (16rF0 | (u >> 18));
		b[k++] = byte (16r80 | ((u >> 12) & 16r3F));
		b[k++] = byte (16r80 | ((u >> 6) & 16r3F));
		b[k++] = byte (16r80 | (u & 16r3F));
	}
	return k;
}

# A blob string is leb128 (len<<1 | wide) then bytes or UTF-16 units.
getstr(r: ref R): string
{
	ln := leb(r);
	wide := ln & 1;
	n := ln >> 1;
	if(n < 0 || r.p + (n << wide) > len r.d){
		fail(r, "string past end");
		return "";
	}
	if(wide == 0){
		hi := 0;
		for(jj := 0; jj < n; jj++)
			if(int r.d[r.p + jj] >= 128)
				hi = 1;
		if(!hi){
			s := string r.d[r.p:r.p+n];
			r.p += n;
			return s;
		}
		# latin1 atom: widen to UTF-8
		bu := array[3*n + 1] of byte;
		k := 0;
		for(j2 := 0; j2 < n; j2++)
			k = utf8(int r.d[r.p + j2], bu, k);
		r.p += n;
		return string bu[0:k];
	}
	bu := array[4*n + 1] of byte;
	k := 0;
	i := 0;
	while(i < n){
		u := int r.d[r.p + 2*i] | (int r.d[r.p + 2*i + 1] << 8);
		if(u >= 16rD800 && u <= 16rDBFF && i + 1 < n){
			lo := int r.d[r.p + 2*i + 2] | (int r.d[r.p + 2*i + 3] << 8);
			if(lo >= 16rDC00 && lo <= 16rDFFF){
				u = 16r10000 + ((u - 16rD800) << 10) + (lo - 16rDC00);
				i++;
			}
		}
		k = utf8(u, bu, k);
		i++;
	}
	r.p += 2*n;
	return string bu[0:k];
}

# atom ids are either a builtin (< AtomEnd) or an index in the blob table
resolve(r: ref R, v: int): string
{
	if(v < 0)
		return sys->sprint("%d", v & 16r7FFFFFFF);
	if(v < r.firstatom)
		return meta->atom(v);
	idx := v - r.firstatom;
	if(idx < 0 || idx >= len r.atoms)
		return sys->sprint("@badatom%d", idx);
	return r.atoms[idx];
}

getatom(r: ref R): string
{
	v := leb(r);
	if(v & 1)
		return sys->sprint("%d", v >> 1);
	return resolve(r, v >> 1);
}

bits2real(u: big): real
{
	sign := 0;
	if((u >> 63) != big 0)
		sign = 1;
	e := int ((u >> 52) & big 16r7FF);
	m := u & big 16rFFFFFFFFFFFFF;
	x: real;
	if(e == 0){
		# subnormal: m / 2^52 is exact, then one correctly
		# rounded division by 2^1022 gives m / 2^1074
		x = real m;
		x = x / 4503599627370496.0;
		x = x / 4.4942328371557898e307;
	}else if(e == 16r7FF)
		x = 1.0e308 * 10.0;	# inf/nan: print something large
	else{
		x = real m + 4503599627370496.0;	# 2^52
		exp := e - 1075;
		i: int;
		if(exp >= 0){
			for(i = 0; i < exp; i++)
				x = x * 2.0;
		}else{
			for(i = 0; i < -exp; i++)
				x = x / 2.0;
		}
	}
	if(sign)
		x = -x;
	return x;
}

addobj(r: ref R, o: ref Obj)
{
	if(r.nobj >= len r.objs){
		na := array[len r.objs * 2] of ref Obj;
		for(i := 0; i < r.nobj; i++)
			na[i] = r.objs[i];
		r.objs = na;
	}
	r.objs[r.nobj++] = o;
}

getfunc(r: ref R): ref Func
{
	f := ref Func;
	f.rr = r;
	f.evalcap = 0;
	f.flags = u16(r) | (1 << 15);
	f.jsmode = u8(r);
	f.name = getatom(r);
	f.nargs = leb(r);
	f.nvars = leb(r);
	f.ndef = leb(r);
	f.nstack = leb(r);
	f.nclose = leb(r);
	f.ncpool = leb(r);
	f.bclen = leb(r);
	nloc := leb(r);
	if(nloc < 0 || nloc > 65536){
		fail(r, "bad vardef count");
		return f;
	}
	f.locals = array[nloc] of Local;
	i: int;
	for(i = 0; i < nloc; i++){
		nm := getatom(r);
		f.locals[i] = Local(nm, leb(r), leb(r), u8(r));
	}
	f.closures = array[f.nclose] of Closure;
	for(i = 0; i < f.nclose; i++){
		nm := getatom(r);
		f.closures[i] = Closure(nm, leb(r), u8(r));
	}
	if(r.p + f.bclen > len r.d){
		fail(r, "bytecode past end");
		return f;
	}
	f.code = array[f.bclen] of byte;
	for(i = 0; i < f.bclen; i++)
		f.code[i] = r.d[r.p + i];
	r.p += f.bclen;
	if((f.flags & (1 << 10)) != 0){	# has_debug
		f.filename = getatom(r);
		pl := leb(r);
		if(pl > 0 && r.p + pl <= len r.d)
			r.p += pl;
		sl := leb(r);
		if(sl > 0 && r.p + sl <= len r.d){
			f.source = string r.d[r.p:r.p+sl];
			r.p += sl;
		}
	}
	f.cp = array[f.ncpool] of V;
	for(i = 0; i < f.ncpool; i++)
		f.cp[i] = getval(r);
	return f;
}

getobject(r: ref R): ref Obj
{
	o := ref Obj;
	o.cls = 0;
	addobj(r, o);
	n := leb(r);
	if(n < 0 || n > 65536){
		fail(r, "bad prop count");
		return o;
	}
	o.props = array[n] of Prop;
	for(i := 0; i < n; i++){
		nm := getatom(r);
		o.props[i] = Prop(nm, getval(r), 0);
	}
	o.nprop = n;
	return o;
}

getarray(r: ref R, t: int): ref Obj
{
	o := ref Obj;
	o.cls = 1;
	o.nkind = 4;	# OK_LIST in jsvm
	if(t == TTEMPLATE)
		o.cls = 2;
	addobj(r, o);
	n := leb(r);
	if(n < 0 || n > 1 << 20){
		fail(r, "bad array count");
		return o;
	}
	o.elems = array[n] of V;
	for(i := 0; i < n; i++)
		o.elems[i] = getval(r);
	o.nelem = n;
	if(t == TTEMPLATE){
		raw := getval(r);	# raw strings array, or undefined
		if(raw.tag == VOBJ){
			o.frozen = 1;
			if(raw.o != nil)
				raw.o.frozen = 1;
			o.props = array[1] of Prop;
			o.props[0] = Prop("raw", raw, 7);
			o.nprop = 1;
		}
	}
	return o;
}

getbuffer(r: ref R, t: int): ref Obj
{
	o := ref Obj;
	o.cls = 3;
	if(t == TSAB)
		o.cls = 5;
	addobj(r, o);
	n := leb(r);
	if(n < 0 || r.p + n > len r.d){
		fail(r, "bad buffer length");
		return o;
	}
	g := ref Big;
	g.bytes = array[n] of byte;
	for(i := 0; i < n; i++)
		g.bytes[i] = r.d[r.p + i];
	r.p += n;
	o.buf = g;
	return o;
}

gettyped(r: ref R): ref Obj
{
	o := ref Obj;
	o.cls = 4;
	o.etype = u8(r);
	nel := leb(r);
	o.off = leb(r);
	o.nelem = nel;
	addobj(r, o);
	bv := getval(r);
	if(bv.tag == VOBJ)
		o.buf = bv.o.buf;
	return o;
}

getdate(r: ref R): ref Obj
{
	o := ref Obj;
	o.cls = 6;
	addobj(r, o);
	v := getval(r);
	if(v.tag == VREAL)
		o.dval = v.r;
	else if(v.tag == VINT)
		o.dval = real v.b;
	return o;
}

getobjvalue(r: ref R): ref Obj
{
	o := ref Obj;
	o.cls = 7;
	addobj(r, o);
	v := getval(r);
	if(v.tag == VSTR)
		o.boxed = v.s;
	else if(v.tag == VINT)
		o.boxed = sys->sprint("%d", v.b);
	else if(v.tag == VBOOL){
		if(v.b)
			o.boxed = "true";
		else
			o.boxed = "false";
	}
	return o;
}

bigfrombytes(b: ref Big): big
{
	n := len b.bytes;
	u := big 0;
	start := 0;
	if(n > 8)
		start = n - 8;
	for(i := n - 1; i >= start; i--)
		u = (u << 8) | big int b.bytes[i];
	if(b.neg){
		lim := n - start;
		if(lim < 8)
			u = u - (big 1 << (8 * lim));
	}
	return u;
}

# fill in the wide (base 1e18 limb) form for literals beyond int64
JSWBL: con 48;

biglimbs(b: ref Big)
{
	n := len b.bytes;
	if(n <= 0)
		return;
	mag := array[n] of byte;
	carry := 0;
	i: int;
	if(b.neg != 0){
		carry = 1;
		for(i = 0; i < n; i++){
			v := (255 - int b.bytes[i]) + carry;
			if(v > 255){
				v = v - 256;
				carry = 1;
			}else
				carry = 0;
			mag[i] = byte v;
		}
	}else{
		for(i = 0; i < n; i++)
			mag[i] = b.bytes[i];
	}
	limbs := array[2 * JSWBL] of big;
	nl := 1;
	limbs[0] = big 0;
	for(i = n - 1; i >= 0; i--){
		c := big int mag[i];
		for(j := 0; j < nl; j++){
			t := limbs[j] * big 256 + c;
			limbs[j] = t % big 1000000000;
			c = t / big 1000000000;
		}
		while(c > big 0){
			if(nl < 2 * JSWBL){
				limbs[nl] = c % big 1000000000;
				nl++;
			}
			c = c / big 1000000000;
		}
	}
	lb := array[JSWBL] of big;
	for(j2 := 0; j2 < JSWBL; j2++){
		lo9 := big 0;
		hi9 := big 0;
		if(2*j2 < nl)
			lo9 = limbs[2*j2];
		if(2*j2+1 < nl)
			hi9 = limbs[2*j2+1];
		lb[j2] = lo9 + hi9 * big 1000000000;
	}
	b.limbs = lb;
	b.nlimb = JSWBL;
	b.w = 0;
	for(j3 := 2; j3 < JSWBL; j3++)
		if(lb[j3] != big 0){
			b.w = 1;
			break;
		}
	if(b.w == 0){
		fits := 0;
		if(lb[1] < big 9)
			fits = 1;
		else if(lb[1] == big 9 &&
		    lb[0] <= big 223372036854775807)
			fits = 1;
		if(fits == 0)
			b.w = 1;
		if(b.neg != 0 && lb[1] == big 0 && lb[0] == big 0)
			b.w = 0;
	}
}

getbig(r: ref R): ref Big
{
	g := ref Big;
	n := leb(r);
	if(n == 0)
		return g;
	if(n < 0 || r.p + n > len r.d){
		fail(r, "bad bigint length");
		return g;
	}
	g.bytes = array[n] of byte;
	for(i := 0; i < n; i++)
		g.bytes[i] = r.d[r.p + i];
	if((int g.bytes[n-1] & 16r80) != 0)
		g.neg = 1;	# two's complement, sign bit set
	r.p += n;
	return g;
}

getmodule(r: ref R): ref Mod
{
	m := ref Mod;
	m.name = getatom(r);
	m.env = nil;
	n := leb(r);
	if(n < 0 || n > 4096){
		fail(r, "bad module count");
		return m;
	}
	m.reqs = array[n] of Prop;
	i: int;
	for(i = 0; i < n; i++){
		nm := getatom(r);
		m.reqs[i] = Prop(nm, getval(r), 0);
	}
	ne := leb(r);
	t: int;
	m.exports = array[ne] of Export;
	for(i = 0; i < ne; i++){
		t = u8(r);
		if(t == 0){	# JS_EXPORT_TYPE_LOCAL
			m.exports[i].kind = 0;
			m.exports[i].vidx = leb(r);
			m.exports[i].name = getatom(r);
		}else{
			m.exports[i].kind = 1;
			m.exports[i].req = leb(r);
			m.exports[i].local = getatom(r);
			m.exports[i].name = getatom(r);
		}
	}
	m.nexport = ne;
	ns := leb(r);
	m.stars = array[ns] of int;
	for(i = 0; i < ns; i++)
		m.stars[i] = leb(r);
	m.nstar = ns;
	ni := leb(r);
	m.imports = array[ni] of Import;
	for(i = 0; i < ni; i++){
		m.imports[i].vidx = leb(r);
		m.imports[i].isstar = u8(r);
		m.imports[i].isdefer = u8(r);
		m.imports[i].issource = u8(r);
		m.imports[i].name = getatom(r);
		m.imports[i].req = leb(r);
	}
	m.nimport = ni;
	m.tla = u8(r);
	fl := getval(r);
	if(fl.tag == VFUNC)
		m.func = fl.f;
	return m;
}

getval(r: ref R): V
{
	v: V;
	t := u8(r);
	case t {
	TNULL =>
		v.tag = VNULL;
	TUNDEF =>
		v.tag = VUNDEF;
	TBOOLF =>
		v.tag = VBOOL;
	TBOOLT =>
		v.tag = VBOOL;
		v.b = 1;
	TINT =>
		v.tag = VINT;
		v.b = sleb(r);
	TFLOAT =>
		v.tag = VREAL;
		v.r = bits2real(u64(r));
	TSTRING =>
		v.tag = VSTR;
		v.s = getstr(r);
	TOBJECT =>
		v.tag = VOBJ;
		v.o = getobject(r);
	TARRAY or TTEMPLATE =>
		v.tag = VOBJ;
		v.o = getarray(r, t);
	TBIG =>
		v.tag = VBIG;
		v.g = getbig(r);
		v.bigv = bigfrombytes(v.g);
		biglimbs(v.g);
	TFUNC =>
		v.tag = VFUNC;
		v.f = getfunc(r);
	TMODULE =>
		v.tag = VMOD;
		v.m = getmodule(r);
	TTYPED =>
		v.tag = VOBJ;
		v.o = gettyped(r);
	TBUFFER or TSAB =>
		v.tag = VOBJ;
		v.o = getbuffer(r, t);
	TDATE =>
		v.tag = VOBJ;
		v.o = getdate(r);
	TOBJVALUE =>
		v.tag = VOBJ;
		v.o = getobjvalue(r);
	TREF =>
		idx := leb(r);
		v.tag = VOBJ;
		if(idx >= 0 && idx < r.nobj)
			v.o = r.objs[idx];
		else
			fail(r, "reference out of range");
	* =>
		fail(r, sys->sprint("bad tag %d at %d", t, r.p - 1));
	}
	return v;
}



read(data: array of byte): (ref R, string)
{
	r := ref R;
	r.d = data;
	r.p = 0;
	r.objs = array[256] of ref Obj;
	if(loadmeta() < 0)
		return (r, "cannot load jsmeta");
	ver := u8(r);
	if(ver != 5)
		return (r, sys->sprint("version %d, expected 5", ver));
	natoms := leb(r);
	# atoms are LEB strings; each needs at least one byte in the blob
	if(natoms < 0 || natoms > len r.d)
		return (r, "bad atom count");
	r.atoms = array[natoms] of string;
	for(i := 0; i < natoms; i++)
		r.atoms[i] = getstr(r);
	r.firstatom = 1;
	if(r.p < len r.d && (int r.d[r.p] == TFUNC || int r.d[r.p] == TMODULE))
		r.firstatom = meta->AtomEnd;
	r.root = getval(r);
	if(r.bad != "")
		return (r, r.bad);
	return (r, "");
}
