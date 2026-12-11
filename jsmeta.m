JsMeta: module
{
	PATH:	con "/dis/jsmeta.dis";
	AtomEnd:	con 230;
	NOps:	con 267;
	TempStart:	con 182;
	TempEnd:	con 201;
	init:	fn();
	atom:	fn(i: int): string;
	opname:	fn(i: int): string;
	opsize:	fn(i: int): int;
	opfmt:	fn(i: int): string;
};
