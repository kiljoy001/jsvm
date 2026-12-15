implement JsBc;

# Native JavaScript compiler: parse with JsComp and serialize with JsRead.
include "sys.m";
	sys: Sys;
include "draw.m";
include "jsread.m";
	jsread: JsRead;
include "jsmeta.m";
	meta: JsMeta;
include "jscomp.m";
	jc: JsComp;

JsBc: module
{
	init:	fn(nil: ref Draw->Context, argv: list of string);
};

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
	buf := array[nb + 1] of byte;
	got := 0;
	while(got < nb){
		n := sys->read(fd, buf[got:], nb - got);
		if(n <= 0)
			break;
		got += n;
	}
	return (buf[0:got], "");
}

writefile(path: string, data: array of byte): string
{
	fd := sys->create(path, Sys->OWRITE, 8r666);
	if(fd == nil)
		return sys->sprint("%r");
	n := sys->write(fd, data, len data);
	if(n != len data)
		return sys->sprint("%r");
	return "";
}

die(msg: string)
{
	sys->fprint(sys->fildes(2), "jsbc: %s\n", msg);
	raise "fail:" + msg;
}

init(nil: ref Draw->Context, argv: list of string)
{
	sys = load Sys Sys->PATH;
	meta = load JsMeta JsMeta->PATH;
	jsread = load JsRead JsRead->PATH;
	jc = load JsComp JsComp->PATH;
	if(meta == nil || jsread == nil || jc == nil)
		die("cannot load jsmeta/jsread/jscomp: " + sys->sprint("%r"));
	meta->init();
	e := jc->init();
	if(e != "")
		die(e);
	argv = tl argv;
	if(argv == nil)
		die("usage: jsbc in.js out.bc [-m] [-r]");
	inpath := hd argv;
	argv = tl argv;
	if(argv == nil)
		die("missing output path");
	outpath := hd argv;
	argv = tl argv;
	ismod := 0;
	while(argv != nil){
		if(hd argv == "-m")
			ismod = 1;
		argv = tl argv;
	}
	(data, err) := readfile(inpath);
	if(err != "")
		die(inpath + ": " + err);
	src := string data[0:len data];
	rr := ref JsRead->R;
	rr.d = nil;
	rr.p = 0;
	rr.atoms = array[0] of string;
	rr.firstatom = meta->AtomEnd;
	rr.objs = array[0] of ref JsRead->Obj;
	rr.nobj = 0;
	rr.bad = "";
	root: JsRead->V;
	if(ismod != 0){
		(m, cerr) := jc->compilemodule(rr, src, inpath);
		if(cerr != ""){
			if(len cerr < 12 || cerr[0:12] != "SyntaxError:")
				cerr = "SyntaxError: " + cerr;
			die(cerr);
		}
		root.tag = JsRead->VMOD;
		root.m = m;
	}else{
		(f, cerr) := jc->compile(rr, src, 2, nil);
		if(cerr != ""){
			if(len cerr < 12 || cerr[0:12] != "SyntaxError:")
				cerr = "SyntaxError: " + cerr;
			die(cerr);
		}
		root.tag = JsRead->VFUNC;
		root.f = f;
	}
	blob := jsread->write(rr, root);
	werr := writefile(outpath, blob);
	if(werr != "")
		die(outpath + ": " + werr);
	sys->print("jsbc: %s: %d bytes of source -> %d bytes of bytecode\n",
		inpath, len src, len blob);
}
