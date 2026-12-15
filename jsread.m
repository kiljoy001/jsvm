JsRead: module
{
	PATH:	con "/dis/jsread.dis";

	# value tags (VNATIVE = 10 is the VM's own)
	VUNDEF, VNULL, VBOOL, VINT, VREAL, VSTR, VOBJ, VFUNC, VBIG, VMOD: con iota;

Prop: adt {
	name:	string;
	val:	V;
	flags:	int;	# 1 = non-enumerable
};

Then: adt {
	onf:	V;
	onr:	V;
	deriv:	V;
	owner:	int;
};

Local: adt {
	name:	string;
	level:	int;
	next:	int;
	flags:	int;
};

Closure: adt {
	name:	string;
	idx:	int;
	flags:	int;
};

Big: adt {
	neg:	int;
	bytes:	array of byte;
	# wide integers (|value| >= 2^63) keep sign-magnitude limbs in base 1e18
	w:	int;
	nlimb:	int;
	limbs:	array of big;
};

Export: adt {
	name:	string;
	kind:	int;
	vidx:	int;
	req:	int;
	local:	string;
};

Import: adt {
	vidx:	int;
	isstar:	int;
	isdefer:int;
	issource:int;
	name:	string;
	req:	int;
};

Mod: adt {
	name:	string;
	reqs:	array of Prop;
	exports:	array of Export;
	imports:	array of Import;
	stars:	array of int;
	nexport:	int;
	nstar:	int;
	nimport:	int;
	tla:	int;
	func:	ref Func;
	env:	array of ref Obj;
};


Obj: adt {
	nkind:	int;	# runtime kind; cls stays the serialization class
	path:	string;	# DOM path for elements and lists
	tag:	string;	# element tag before it is appended
	cls:	int;
	props:	array of Prop;
	nprop:	int;
	elems:	array of V;
	nelem:	int;
	hbits:	array of byte;	# array hole bitmap
	frozen:	int;
	etype:	int;
	off:	int;
	buf:	ref Big;
	dval:	real;
	boxed:	string;		# response body / boxed value
	pval:	V;		# resolved promise value
	pstate:	int;		# 0 pending, 1 resolved
	thens:	array of Then;	# pending .then continuations
	nthen:	int;
	refkind:	int;		# variable references: 0 global, 1 local, 2 arg
	takind:	int;		# typed array element type, 0 for plain arrays
	ty, tm, td:	int;	# Temporal date fields
	th, tmi, ts:	int;	# Temporal time fields
	tms, tus, tns:	int;	# Temporal sub-second fields
	tbig:	big;		# Temporal instant / large count
	tarr:	array of big;	# Temporal duration fields when they exceed int
	tstr:	string;		# Temporal calendar or time zone id
	tsec:	big;		# Temporal instant: epoch seconds
	tnsec:	int;		# Temporal instant: 0..999999999
	proto:	ref Obj;	# [[Prototype]] for objects made by new
	nullproto:	int;	# Object.create(null): no Object.prototype
	gfn:	V;		# accessor getter
	sfn:	V;		# accessor setter
	cell:	ref Obj;	# live-binding cell for module exports
	isbind:	int;		# namespace property is a live binding
	isns:	int;		# module namespace exotic object
	isdefer:int;		# deferred module namespace exotic object
	hkeys:	array of int;	# weak collection hash table
	hvals:	array of int;
	wid:	int;		# weak collection key identity
	phash:	array of int;	# property-name hash table (index + 1)
};

Func: adt {
	name:	string;
	flags:	int;
	jsmode:	int;
	nargs:	int;
	nvars:	int;
	ndef:	int;
	nstack:	int;
	nclose:	int;
	ncpool:	int;
	bclen:	int;
	locals:	array of Local;
	closures:	array of Closure;
	code:	array of byte;
	cp:	array of V;
	filename:	string;
	source:	string;
	props:	array of Prop;
	nprop:	int;
	rr:	ref R;		# atom/object table this code was decoded from
	evalcap: int;		# captured dynamic eval caller frame id
	sitegen: int;		# template cache parse-unit identity
	wid:	int;		# weak collection key identity
};

V: adt {
	tag:	int;
	env:	array of ref Obj;	# closure cells for captured variables
	b:	int;
	bigv:	big;
	r:	real;
	s:	string;
	o:	ref Obj;
	f:	ref Func;
	g:	ref Big;
	m:	ref Mod;
};

R: adt {
	d:	array of byte;
	p:	int;
	atoms:	array of string;
	firstatom:	int;
	objs:	array of ref Obj;
	nobj:	int;
	bad:	string;
	root:	V;
};


	read:	fn(data: array of byte): (ref R, string);
	write:	fn(r: ref R, root: V): array of byte;
	resolve:	fn(r: ref R, v: int): string;
};
