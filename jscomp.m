JsComp: module
{
	PATH:	con "/dis/jscomp.dis";

	# mode: 0 = global/indirect eval, 1 = direct eval
	init:	fn(): string;
	compile:	fn(r: ref JsRead->R, src: string, mode: int, parent: ref JsRead->Func): (ref JsRead->Func, string);
	compilemodule:	fn(r: ref JsRead->R, src: string, name: string): (ref JsRead->Mod, string);
};
