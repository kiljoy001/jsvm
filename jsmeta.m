JsMeta: module
{
	PATH:	con "/dis/jsmeta.dis";
	AtomEnd:	con 231;
	NOps:	con 270;
	TempStart:	con 185;
	TempEnd:	con 204;
	init:	fn();
	atom:	fn(i: int): string;
	opname:	fn(i: int): string;
	opsize:	fn(i: int): int;
	opfmt:	fn(i: int): string;
};
