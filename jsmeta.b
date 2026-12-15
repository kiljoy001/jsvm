implement JsMeta;

include "jsmeta.m";

alist: array of string;
onames: array of string;
osizes: array of int;
ofmts: array of string;

init()
{
	alist = array[] of {
		"null", "false", "true", "if", "else", "return",
		"var", "this", "delete", "void", "typeof", "new",
		"in", "instanceof", "do", "while", "for", "break",
		"continue", "switch", "case", "default", "throw", "try",
		"catch", "finally", "function", "debugger", "with", "class",
		"const", "enum", "export", "extends", "import", "super",
		"implements", "interface", "let", "package", "private", "protected",
		"public", "static", "yield", "await", "", "length",
		"fileName", "lineNumber", "columnNumber", "message", "cause", "errors",
		"stack", "name", "toString", "toLocaleString", "valueOf", "eval",
		"prototype", "constructor", "configurable", "writable", "enumerable", "value",
		"get", "set", "of", "__proto__", "undefined", "number",
		"boolean", "string", "object", "symbol", "integer", "unknown",
		"arguments", "callee", "caller", "<eval>", "<ret>", "<var>",
		"<arg_var>", "<with>", "lastIndex", "target", "index", "input",
		"defineProperties", "apply", "join", "concat", "split", "construct",
		"getPrototypeOf", "setPrototypeOf", "isExtensible", "preventExtensions", "has", "deleteProperty",
		"defineProperty", "getOwnPropertyDescriptor", "ownKeys", "add", "done", "next",
		"values", "source", "defer", "flags", "global", "unicode",
		"raw", "new.target", "this.active_func", "<home_object>", "<computed_field>", "<static_computed_field>",
		"<class_fields_init>", "<brand>", "#constructor", "as", "from", "meta",
		"*default*", "*", "Module", "then", "resolve", "reject",
		"promise", "proxy", "revoke", "async", "exec", "groups",
		"indices", "status", "reason", "globalThis", "bigint", "-0",
		"Infinity", "-Infinity", "NaN", "hasIndices", "ignoreCase", "multiline",
		"dotAll", "sticky", "unicodeSets", "not-equal", "timed-out", "ok",
		"toJSON", "Object", "Array", "Error", "Number", "String",
		"Boolean", "Symbol", "Arguments", "Math", "JSON", "Date",
		"Function", "GeneratorFunction", "ForInIterator", "RegExp", "ArrayBuffer", "SharedArrayBuffer",
		"Uint8ClampedArray", "Int8Array", "Uint8Array", "Int16Array", "Uint16Array", "Int32Array",
		"Uint32Array", "BigInt64Array", "BigUint64Array", "Float16Array", "Float32Array", "Float64Array",
		"DataView", "BigInt", "WeakRef", "FinalizationRegistry", "Map", "Set",
		"WeakMap", "WeakSet", "Map Iterator", "Set Iterator", "Array Iterator", "String Iterator",
		"RegExp String Iterator", "Generator", "Proxy", "Promise", "PromiseResolveFunction", "PromiseRejectFunction",
		"AsyncFunction", "AsyncFunctionResolve", "AsyncFunctionReject", "AsyncGeneratorFunction", "AsyncGenerator", "EvalError",
		"RangeError", "ReferenceError", "SyntaxError", "TypeError", "URIError", "InternalError",
		"<brand>", "Symbol.toPrimitive", "Symbol.iterator", "Symbol.match", "Symbol.matchAll", "Symbol.replace",
		"Symbol.search", "Symbol.split", "Symbol.toStringTag", "Symbol.isConcatSpreadable", "Symbol.hasInstance", "Symbol.species",
		"Symbol.unscopables", "Symbol.asyncIterator",
	};
	onames = array[] of {
		"invalid", "push_i32", "push_const", "fclosure",
		"push_atom_value", "private_symbol", "undefined", "null",
		"push_this", "push_false", "push_true", "object",
		"special_object", "rest", "drop", "nip",
		"nip1", "dup", "dup1", "dup2",
		"dup3", "insert2", "insert3", "insert4",
		"perm3", "perm4", "perm5", "swap",
		"swap2", "rot3l", "rot3r", "rot4l",
		"rot5l", "call_constructor", "call", "tail_call",
		"call_method", "tail_call_method", "array_from", "apply",
		"return", "return_undef", "check_ctor_return", "check_ctor",
		"init_ctor", "check_brand", "add_brand", "return_async",
		"throw", "throw_error", "eval", "apply_eval",
		"regexp", "get_super", "import", "import_defer",
		"import_source", "check_var", "get_var_undef", "get_var",
		"put_var", "put_var_init", "put_var_strict", "get_ref_value",
		"put_ref_value", "define_var", "check_define_var", "define_func",
		"get_field", "get_field2", "put_field", "get_private_field",
		"put_private_field", "define_private_field", "get_array_el", "get_array_el2",
		"get_array_el3", "put_array_el", "get_super_value", "put_super_value",
		"define_field", "set_name", "set_name_computed", "set_proto",
		"set_home_object", "define_array_el", "append", "copy_data_properties",
		"define_method", "define_method_computed", "define_class", "define_class_computed",
		"get_loc", "put_loc", "set_loc", "get_arg",
		"put_arg", "set_arg", "get_var_ref", "put_var_ref",
		"set_var_ref", "set_loc_uninitialized", "get_loc_check", "put_loc_check",
		"put_loc_check_init", "get_loc_checkthis", "get_var_ref_check", "put_var_ref_check",
		"put_var_ref_check_init", "close_loc", "if_false", "if_true",
		"goto", "catch", "gosub", "ret",
		"nip_catch", "to_object", "to_propkey", "with_get_var",
		"with_put_var", "with_delete_var", "with_make_ref", "with_get_ref",
		"make_loc_ref", "make_arg_ref", "make_var_ref_ref", "make_var_ref",
		"for_in_start", "for_of_start", "for_await_of_start", "for_in_next",
		"for_of_next", "for_await_of_next", "iterator_check_object", "iterator_get_value_done",
		"iterator_close", "iterator_next", "iterator_call", "initial_yield",
		"yield", "yield_star", "async_yield_star", "await",
		"neg", "plus", "dec", "inc",
		"post_dec", "post_inc", "dec_loc", "inc_loc",
		"add_loc", "not", "lnot", "typeof",
		"delete", "delete_var", "mul", "div",
		"mod", "add", "sub", "pow",
		"shl", "sar", "shr", "lt",
		"lte", "gt", "gte", "instanceof",
		"in", "eq", "neq", "strict_eq",
		"strict_neq", "and", "xor", "or",
		"is_undefined_or_null", "private_in", "push_bigint_i32", "put_field_strict",
		"nop", "enter_scope", "leave_scope", "label",
		"scope_get_var_undef", "scope_get_var", "scope_put_var", "scope_delete_var",
		"scope_make_ref", "scope_get_ref", "scope_put_var_init", "scope_get_var_checkthis",
		"scope_get_private_field", "scope_get_private_field2", "scope_put_private_field", "scope_in_private_field",
		"get_field_opt_chain", "get_array_el_opt_chain", "set_class_name", "line_num",
		"push_minus1", "push_0", "push_1", "push_2",
		"push_3", "push_4", "push_5", "push_6",
		"push_7", "push_i8", "push_i16", "push_const8",
		"fclosure8", "push_empty_string", "get_loc8", "put_loc8",
		"set_loc8", "get_loc0", "get_loc1", "get_loc2",
		"get_loc3", "put_loc0", "put_loc1", "put_loc2",
		"put_loc3", "set_loc0", "set_loc1", "set_loc2",
		"set_loc3", "get_arg0", "get_arg1", "get_arg2",
		"get_arg3", "put_arg0", "put_arg1", "put_arg2",
		"put_arg3", "set_arg0", "set_arg1", "set_arg2",
		"set_arg3", "get_var_ref0", "get_var_ref1", "get_var_ref2",
		"get_var_ref3", "put_var_ref0", "put_var_ref1", "put_var_ref2",
		"put_var_ref3", "set_var_ref0", "set_var_ref1", "set_var_ref2",
		"set_var_ref3", "get_length", "if_false8", "if_true8",
		"goto8", "goto16", "call0", "call1",
		"call2", "call3", "is_undefined", "is_null",
		"typeof_is_undefined", "typeof_is_function",
	};
	osizes = array[] of {
		1, 5, 5, 5, 5, 5, 1, 1, 1, 1, 1, 1,
		2, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
		1, 1, 1, 1, 1, 1, 1, 1, 1, 3, 3, 3,
		3, 3, 3, 3, 1, 1, 1, 1, 1, 1, 1, 1,
		1, 6, 5, 3, 1, 1, 1, 1, 1, 5, 5, 5,
		5, 5, 5, 1, 1, 6, 6, 6, 5, 5, 5, 1,
		1, 1, 1, 1, 1, 1, 1, 1, 5, 5, 1, 1,
		1, 1, 1, 2, 6, 2, 6, 6, 3, 3, 3, 3,
		3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3,
		3, 3, 5, 5, 5, 5, 5, 1, 1, 1, 1, 10,
		10, 10, 10, 10, 7, 7, 7, 5, 1, 1, 1, 1,
		2, 1, 1, 1, 1, 1, 2, 1, 1, 1, 1, 1,
		1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 1, 1,
		1, 5, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
		1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
		1, 1, 5, 5, 1, 3, 3, 5, 7, 7, 7, 7,
		11, 7, 7, 7, 7, 7, 7, 7, 5, 1, 5, 5,
		1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 3, 2,
		2, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1,
		1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
		1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
		1, 1, 1, 1, 1, 1, 2, 2, 2, 3, 1, 1,
		1, 1, 1, 1, 1, 1,
	};
	ofmts = array[] of {
		"none", "i32", "const", "const", "atom", "atom",
		"none", "none", "none", "none", "none", "none",
		"u8", "u16", "none", "none", "none", "none",
		"none", "none", "none", "none", "none", "none",
		"none", "none", "none", "none", "none", "none",
		"none", "none", "none", "npop", "npop", "npop",
		"npop", "npop", "npop", "u16", "none", "none",
		"none", "none", "none", "none", "none", "none",
		"none", "atom_u8", "npop_u16", "u16", "none", "none",
		"none", "none", "none", "atom", "atom", "atom",
		"atom", "atom", "atom", "none", "none", "atom_u8",
		"atom_u8", "atom_u8", "atom", "atom", "atom", "none",
		"none", "none", "none", "none", "none", "none",
		"none", "none", "atom", "atom", "none", "none",
		"none", "none", "none", "u8", "atom_u8", "u8",
		"atom_u8", "atom_u8", "loc", "loc", "loc", "arg",
		"arg", "arg", "var_ref", "var_ref", "var_ref", "loc",
		"loc", "loc", "loc", "loc", "var_ref", "var_ref",
		"var_ref", "loc", "label", "label", "label", "label",
		"label", "none", "none", "none", "none", "atom_label_u8",
		"atom_label_u8", "atom_label_u8", "atom_label_u8", "atom_label_u8", "atom_u16", "atom_u16",
		"atom_u16", "atom", "none", "none", "none", "none",
		"u8", "none", "none", "none", "none", "none",
		"u8", "none", "none", "none", "none", "none",
		"none", "none", "none", "none", "none", "none",
		"loc8", "loc8", "loc8", "none", "none", "none",
		"none", "atom", "none", "none", "none", "none",
		"none", "none", "none", "none", "none", "none",
		"none", "none", "none", "none", "none", "none",
		"none", "none", "none", "none", "none", "none",
		"none", "none", "i32", "atom", "none", "u16",
		"u16", "label", "atom_u16", "atom_u16", "atom_u16", "atom_u16",
		"atom_label_u16", "atom_u16", "atom_u16", "atom_u16", "atom_u16", "atom_u16",
		"atom_u16", "atom_u16", "atom", "none", "u32", "u32",
		"none_int", "none_int", "none_int", "none_int", "none_int", "none_int",
		"none_int", "none_int", "none_int", "i8", "i16", "const8",
		"const8", "none", "loc8", "loc8", "loc8", "none_loc",
		"none_loc", "none_loc", "none_loc", "none_loc", "none_loc", "none_loc",
		"none_loc", "none_loc", "none_loc", "none_loc", "none_loc", "none_arg",
		"none_arg", "none_arg", "none_arg", "none_arg", "none_arg", "none_arg",
		"none_arg", "none_arg", "none_arg", "none_arg", "none_arg", "none_var_ref",
		"none_var_ref", "none_var_ref", "none_var_ref", "none_var_ref", "none_var_ref", "none_var_ref",
		"none_var_ref", "none_var_ref", "none_var_ref", "none_var_ref", "none_var_ref", "none",
		"label8", "label8", "label8", "label16", "npopx", "npopx",
		"npopx", "npopx", "none", "none", "none", "none",
	};
}

atom(i: int): string
{
	if(i <= 0 || i > len alist)
		return "";
	return alist[i-1];
}

# short_opcode_info: temporary ids collide with final ones
opidx(i: int): int
{
	if(i >= 185)
		return i + (204 - 185);
	return i;
}

opname(i: int): string
{
	j := opidx(i);
	if(j < 0 || j >= len onames)
		return "?";
	return onames[j];
}

opsize(i: int): int
{
	j := opidx(i);
	if(j < 0 || j >= len osizes)
		return 1;
	return osizes[j];
}

opfmt(i: int): string
{
	j := opidx(i);
	if(j < 0 || j >= len ofmts)
		return "";
	return ofmts[j];
}
