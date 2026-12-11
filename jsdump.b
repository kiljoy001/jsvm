implement JsDump;

#
# Print a QuickJS bytecode blob: jsread decodes it, jsmeta names the
# opcodes.
#
include "sys.m";
	sys: Sys;
include "draw.m";
include "jsread.m";
	jsread: JsRead;
include "jsmeta.m";
	meta: JsMeta;

JsDump: module
{
	init:	fn(nil: ref Draw->Context, argv: list of string);
};

rr: ref JsRead->R;

# ---------- display ----------

printval(v: JsRead->V, ind: string)
{
	case v.tag {
	JsRead->VUNDEF =>
		sys->print("undefined\n");
	JsRead->VNULL =>
		sys->print("null\n");
	JsRead->VBOOL =>
		if(v.b)
			sys->print("true\n");
		else
			sys->print("false\n");
	JsRead->VINT =>
		sys->print("%d\n", v.b);
	JsRead->VREAL =>
		sys->print("%g\n", v.r);
	JsRead->VSTR =>
		sys->print("\"%s\"\n", v.s);
	JsRead->VBIG =>
		if(v.g.neg)
			sys->print("bigint- %d bytes\n", len v.g.bytes);
		else
			sys->print("bigint+ %d bytes\n", len v.g.bytes);
	JsRead->VOBJ =>
		printobj(v.o, ind);
	JsRead->VFUNC =>
		printfunc(v.f, ind);
	JsRead->VMOD =>
		sys->print("module \"%s\" reqs=%d exports=%d imports=%d stars=%d tla=%d\n",
			v.m.name, len v.m.reqs, v.m.nexport, v.m.nimport,
			v.m.nstar, v.m.tla);
		for(i := 0; i < len v.m.reqs; i++)
			sys->print("%s  req %d: %s\n", ind, i,
				v.m.reqs[i].name);
		for(i = 0; i < v.m.nexport; i++){
			ex := v.m.exports[i];
			if(ex.kind == 0)
				sys->print("%s  export %s = local %d\n",
					ind, ex.name, ex.vidx);
			else
				sys->print("%s  export %s = req %d . %s\n",
					ind, ex.name, ex.req, ex.local);
		}
		for(i = 0; i < v.m.nstar; i++)
			sys->print("%s  star from req %d\n", ind,
				v.m.stars[i]);
		for(i = 0; i < v.m.nimport; i++)
			sys->print("%s  import %s idx=%d star=%d req=%d\n",
				ind, v.m.imports[i].name,
				v.m.imports[i].vidx, v.m.imports[i].isstar,
				v.m.imports[i].req);
		if(v.m.func != nil)
			printfunc(v.m.func, ind + "  ");
	}
}

printobj(o: ref JsRead->Obj, ind: string)
{
	if(len ind > 40){
		sys->print("...(cycle)\n");
		return;
	}
	case o.cls {
	0 =>
		sys->print("object(%d)\n", o.nprop);
		for(i := 0; i < o.nprop; i++){
			sys->print("%s  .%s = ", ind, o.props[i].name);
			printval(o.props[i].val, ind + "  ");
		}
	1 or 2 =>
		if(o.cls == 2)
			sys->print("template array(%d)", o.nelem);
		else
			sys->print("array(%d)", o.nelem);
		if(o.frozen)
			sys->print(" frozen");
		sys->print("\n");
		for(i := 0; i < o.nelem; i++){
			sys->print("%s  [%d] = ", ind, i);
			printval(o.elems[i], ind + "  ");
		}
	3 or 4 or 5 =>
		if(o.cls == 3)
			sys->print("buffer");
		else if(o.cls == 5)
			sys->print("sab");
		else
			sys->print("typedarray");
		nb := 0;
		if(o.buf != nil)
			nb = len o.buf.bytes;
		sys->print("(%d bytes, type %d, off %d)\n", nb, o.etype, o.off);
	6 =>
		sys->print("date(%g)\n", o.dval);
	7 =>
		sys->print("boxed(%s)\n", o.boxed);
	}
}

op16(b: array of byte, p: int): int
{
	if(p + 1 >= len b)
		return 0;
	return int b[p] | (int b[p+1] << 8);
}

op32(b: array of byte, p: int): int
{
	if(p + 3 >= len b)
		return 0;
	return int b[p] | (int b[p+1] << 8) | (int b[p+2] << 16) | (int b[p+3] << 24);
}

printop(f: ref JsRead->Func, r: ref JsRead->R)
{
	pos := 0;
	while(pos < f.bclen){
		op := int f.code[pos];
		nm := meta->opname(op);
		sz := meta->opsize(op);
		fm := meta->opfmt(op);
		sys->print("\t%4d  %-20s", pos, nm);
		if(fm == "atom"){
			sys->print(" %s", jsread->resolve(r, op32(f.code, pos+1)));
		}else if(fm == "atom_u8"){
			sys->print(" %s %d", jsread->resolve(r, op32(f.code, pos+1)),
				int f.code[pos+5]);
		}else if(fm == "atom_u16"){
			sys->print(" %s %d", jsread->resolve(r, op32(f.code, pos+1)),
				op16(f.code, pos+5));
		}else if(fm == "atom_label_u8"){
			sys->print(" %s ->%d", jsread->resolve(r, op32(f.code, pos+1)),
				int f.code[pos+5]);
		}else if(fm == "atom_label_u16"){
			sys->print(" %s ->%d", jsread->resolve(r, op32(f.code, pos+1)),
				op16(f.code, pos+5));
		}else if(fm == "const" || fm == "u32" || fm == "i32" || fm == "label"){
			sys->print(" %d", op32(f.code, pos+1));
		}else if(fm == "u16" || fm == "i16" || fm == "label16" ||
		    fm == "label_u16"){
			sys->print(" %d", op16(f.code, pos+1));
		}else if(fm == "u8" || fm == "i8" || fm == "loc8" ||
		    fm == "const8" || fm == "label8"){
			sys->print(" %d", int f.code[pos+1]);
		}
		sys->print("\n");
		if(sz <= 0)
			break;
		pos += sz;
	}
}

printfunc(f: ref JsRead->Func, ind: string)
{
	sys->print("function \"%s\" flags=%4ux mode=%d args=%d vars=%d defargs=%d closures=%d cpool=%d stack=%d bclen=%d\n",
		f.name, f.flags, f.jsmode, f.nargs, f.nvars, f.ndef,
		f.nclose, f.ncpool, f.nstack, f.bclen);
	i: int;
	for(i = 0; i < len f.locals; i++)
		sys->print("%s  var %d: %s level=%d next=%d flags=%4ux\n",
			ind, i, f.locals[i].name, f.locals[i].level,
			f.locals[i].next, f.locals[i].flags);
	for(i = 0; i < len f.closures; i++)
		sys->print("%s  closure %d: %s idx=%d flags=%4ux\n",
			ind, i, f.closures[i].name, f.closures[i].idx,
			f.closures[i].flags);
	for(i = 0; i < f.ncpool; i++){
		if(f.cp[i].tag == JsRead->VFUNC){
			sys->print("%s  cpool[%d]:\n", ind, i);
			printfunc(f.cp[i].f, ind + "    ");
		}
	}
	if(f.bclen > 0 && ind != ""){
		sys->print("%s  opcodes:\n", ind);
		printop(f, rr);
	}
}

readfile(path: string): (array of byte, string)
{
	fd := sys->open(path, Sys->OREAD);
	if(fd == nil)
		return (nil, sys->sprint("%r"));
	(ok, d) := sys->fstat(fd);
	if(ok < 0)
		return (nil, sys->sprint("%r"));
	nb := int d.length;
	if(nb < 0)
		nb = 0;
	buf := array[nb] of byte;
	n := sys->read(fd, buf, len buf);
	if(n < 0)
		return (nil, sys->sprint("%r"));
	return (buf[0:n], "");
}

init(nil: ref Draw->Context, argv: list of string)
{
	sys = load Sys Sys->PATH;
	meta = load JsMeta JsMeta->PATH;
	jsread = load JsRead JsRead->PATH;
	if(meta == nil || jsread == nil){
		sys->print("jsdump: cannot load jsmeta/jsread: %r\n");
		return;
	}
	meta->init();

	argv = tl argv;
	if(argv == nil){
		sys->print("usage: jsdump file.bc\n");
		return;
	}
	(data, err) := readfile(hd argv);
	if(err != ""){
		sys->print("jsdump: %s: %s\n", hd argv, err);
		return;
	}

	(r0, rerr) := jsread->read(data);
	if(rerr != ""){
		sys->print("jsdump: %s\n", rerr);
		return;
	}
	rr = r0;
	root := rr.root;
	sys->print("version 5, %d atoms\n", len rr.atoms);
printval(root, "");
	sys->print("ok: %d bytes consumed of %d\n", rr.p, len data);
	if(root.tag == JsRead->VFUNC){
		sys->print("-- bytecode (%d bytes) --\n", root.f.bclen);
		printop(root.f, rr);
	}
}

