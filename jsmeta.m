JsMeta: module
{
	PATH:	con "/dis/jsmeta.dis";
	AtomEnd:	con 231;
	NOps:	con 269;
	TempStart:	con 184;
	TempEnd:	con 203;
	init:	fn();
	atom:	fn(i: int): string;
	opname:	fn(i: int): string;
	opsize:	fn(i: int): int;
	opfmt:	fn(i: int): string;
};
