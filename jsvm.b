implement JsVm;

#
# The VM: executes what jsread decodes. The host side is 9P mounts; the
# async work is procs feeding an alt loop.
#
include "sys.m";
	sys: Sys;
include "draw.m";
include "jsread.m";
	jsread: JsRead;
include "jsmeta.m";
	meta: JsMeta;
include "jscomp.m";
	jc: JsComp;
include "daytime.m";
	daytime: Daytime;
include "math.m";
	mt: Math;

JsVm: module
{
	init:	fn(nil: ref Draw->Context, argv: list of string);
};

OK_PLAIN, OK_DOC, OK_ELEM, OK_CLASS, OK_LIST, OK_PROMISE, OK_RESP, OK_DATE,
OK_ITER, OK_REF, OK_BOX, OK_CATCH, OK_ACCESSOR, OK_GEN, OK_SYMBOL,
OK_BOUND, OK_GLOBAL, OK_STRPROTO, OK_SUPER, OK_MAP, OK_SET, OK_PROXY,
OK_ASYNC,
OK_ABUF, OK_DVIEW, OK_FORIN, OK_REGEX, OK_LIVEBIND: con iota;

VNATIVE: con 10;

# one iota group: separate `con iota` declarations restart at 0
# one iota group, ordered so range checks are contiguous:
# host/DOM, then JSON/parsing, Math, strings, arrays, promises, dates
N_PRINT, N_TIMER, N_GETBYID, N_QUERY, N_CREATE, N_APPEND, N_REMOVE,
N_LISTEN, N_TOGGLE, N_ADDCLASS, N_REMCLASS, N_CONTAINS, N_STRING, N_NUMBER,
N_FETCH, N_THEN, N_TEXT, N_TRIM,
N_LOG, N_JSON_STRINGIFY, N_JSON_PARSE, N_OBJ_KEYS,
N_PARSEINT, N_PARSEFLOAT,
N_MATH_ABS, N_MATH_FLOOR, N_MATH_CEIL, N_MATH_ROUND, N_MATH_MAX, N_MATH_MIN,
N_MATH_SQRT, N_MATH_POW,
N_STR_CHARAT, N_STR_INDEXOF, N_STR_SLICE, N_STR_SUBSTRING, N_STR_UPPER,
N_STR_LOWER, N_STR_SPLIT, N_STR_INCLUDES, N_STR_STARTS, N_STR_ENDS,
N_STR_REPEAT, N_STR_CONCAT, N_STR_TOSTRING,
N_STR_REPLACE, N_STR_LASTINDEXOF, N_STR_CHARCODE, N_STR_PADSTART, N_STR_PADEND,
N_ARR_PUSH, N_ARR_POP, N_ARR_JOIN, N_ARR_INDEXOF, N_ARR_SLICE, N_ARR_FOREACH,
N_ARR_MAP, N_ARR_FILTER, N_ARR_SORT, N_ARR_REVERSE, N_ARR_CONCAT, N_ARR_INCLUDES,
N_CATCH,
N_DATE_CTOR, N_DATE_NOW, N_DATE_PARSE, N_DATE_UTC,
N_DATE_GETTIME, N_DATE_ISO, N_DATE_YEAR, N_DATE_MONTH, N_DATE_DAY,
N_DATE_WEEKDAY, N_DATE_HOURS, N_DATE_MINS, N_DATE_SECS, N_DATE_MS,
N_ERROR_CTOR, N_ABORT, N_DONOTEVAL, N_GC, N_DETACH, N_EVALSCRIPT, N_ESCAPE, N_UNESCAPE,
N_REGEX_SYM_MATCH, N_REGEX_SYM_REPLACE, N_REGEX_SYM_SEARCH, N_REGEX_SYM_SPLIT,
N_REGEX_SYM_MATCHALL,
N_OBJECT_CTOR, N_ARRAY_CTOR, N_ARR_ISARRAY, N_ISNAN,
N_ERROR, N_TYPEERROR, N_RANGEERROR, N_REFERROR, N_SYNTAXERROR,
N_EVALERROR, N_URIERROR, N_TOSTRING, N_VALUEOF, N_BOOLEAN, N_EVAL,
N_STR_FROMCHAR, N_NUM_ISNAN, N_NUM_ISFINITE, N_OBJ_DEFPROP,
N_GEN_NEXT, N_GEN_RETURN, N_GEN_THROW, N_ARR_ITER, N_ITER_NEXTF,
N_SYMBOL, N_FUNC_CALL, N_FUNC_APPLY, N_FUNC_BIND, N_FUNCTION,
N_HASOWN, N_PROPENUM,
N_ARR_EVERY, N_ARR_SOME, N_ARR_REDUCE, N_ARR_REDUCER, N_ARR_LASTINDEX,
N_ARR_SPLICE, N_ARR_FILL, N_ARR_FIND, N_ARR_FINDINDEX, N_ARR_COPYWITHIN,
N_ARR_AT, N_ARR_FLAT, N_ARR_FLATMAP, N_ARR_ENTRIES, N_ARR_KEYS, N_ARR_VALUES,
N_ARR_FROM, N_ARR_OF,
N_OBJ_NAMES, N_OBJ_OWNNAMES, N_OBJ_DESC, N_OBJ_DESCS, N_OBJ_PROTO, N_OBJ_CREATE, N_OBJ_DEFPROPS,
N_OBJ_FREEZE, N_OBJ_SEAL, N_OBJ_PREVENT, N_OBJ_ISEXT, N_OBJ_ISFROZEN,
N_OBJ_ISSEALED, N_OBJ_ASSIGN, N_OBJ_ENTRIES, N_OBJ_VALUES,
N_OBJ_FROMENTRIES, N_OBJ_IS, N_OBJ_SYMBOLS, N_OBJ_KEYITER, N_OBJ_SETPROTO,
N_ARR_FINDLAST, N_ARR_FINDLASTIDX, N_ARR_TOSPLICED, N_ARR_TOREVERSED,
N_ARR_TOSORTED, N_ARR_WITH, N_ARR_TOLOCALE, N_ARR_TOSTRING,
N_STR_SUBSTR, N_STR_AT, N_STR_TRIMSTART, N_STR_TRIMEND, N_STR_LOCALEUP,
N_STR_LOCALELOW, N_STR_LOCALECMP, N_STR_NORMALIZE, N_STR_SEARCH, N_STR_MATCH,
N_STR_REPLACEALL, N_STR_MATCHALL, N_STR_RAW, N_STR_CODEPOINT, N_STR_FROMCODEPOINT,
N_DATE_TZOFF, N_DATE_GETYEAR, N_DATE_SETTIME, N_DATE_UTCSTR, N_DATE_DATESTR,
N_DATE_TIMESTR, N_DATE_LOCALESTR, N_DATE_TOPRIM,
N_SYM_FOR, N_SYM_KEYFOR, N_OBJ_HASOWN, N_OBJ_ISPROTO,
N_MAP_CTOR, N_SET_CTOR, N_WEAKMAP_CTOR, N_WEAKSET_CTOR,
N_MAP_SET, N_MAP_GET, N_MAP_HAS, N_MAP_DELETE, N_MAP_CLEAR, N_MAP_FOREACH,
N_MAP_ENTRIES, N_MAP_KEYS, N_MAP_VALUES, N_MAP_GETORINSERT,
N_MAP_GETORINSERTCOMPUTED,
N_SET_ADD, N_SET_HAS, N_SET_DELETE, N_SET_CLEAR, N_SET_FOREACH,
N_SET_ENTRIES, N_SET_KEYS, N_SET_VALUES, N_SET_UNION, N_SET_INTERSECTION,
N_SET_DIFFERENCE, N_SET_SYMMETRIC, N_SET_ISSUBSET, N_SET_ISSUPERSET,
N_SET_ISDISJOINT,
N_PROMISE_CTOR, N_PROMISE_RESOLVE, N_PROMISE_REJECT, N_PROMISE_FINALLY,
N_PROMISE_RESOLVE_S, N_PROMISE_REJECT_S, N_PROMISE_ALL, N_PROMISE_RACE,
N_PROMISE_ALLSETTLED, N_PROMISE_ANY, N_COMBF, N_COMBR,
N_PROMISECAP_EXEC, N_SPECIES_GET,
N_DS_CTOR, N_ADS_CTOR, N_DS_USE, N_DS_ADOPT, N_DS_DEFER, N_DS_MOVE,
N_DS_DISPOSE, N_ADS_DISPOSEASYNC, N_DS_DISPOSED, N_SUPERR_CTOR,
N_ERR_TOSTRING, N_ERROR_ISERROR, N_JSON_RAWJSON, N_JSON_ISRAWJSON,
N_ITER_ZIP, N_ITER_ZIPKEYED, N_MAP_GROUPBY,
N_WMAP_SET, N_WMAP_GET, N_WMAP_HAS, N_WMAP_DELETE,
N_WSET_ADD, N_WSET_HAS, N_WSET_DELETE, N_MAP_SIZE, N_SET_SIZE,
N_ITER_RETURN, N_ARR_FROMASYNC, N_FA_STEP, N_FA_VAL,
N_FA_REJ, N_FA_ANEXT, N_FA_ASTEP,
N_REFLECT_GET, N_REFLECT_SET, N_REFLECT_HAS, N_REFLECT_DELETE,
N_REFLECT_OWNKEYS, N_REFLECT_DEFINE, N_REFLECT_DESC, N_REFLECT_GETPROTO,
N_REFLECT_SETPROTO, N_REFLECT_ISEXT, N_REFLECT_PREVENT, N_REFLECT_APPLY,
N_REFLECT_CONSTRUCT, N_OBJ_TOSTRING, N_PROXY_CTOR, N_PROXY_REVOCABLE,
N_PROXY_REVOKE, N_OBJ_VALUEOF_M, N_IN_OP,
N_ABUF_CTOR, N_ABUF_SLICE, N_ABUF_ISVIEW, N_ABUF_RESIZE, N_ABUF_TRANSFER,
N_ABUF_TRANSFERFIXED, N_ABUF_TRANSFERIMM, N_ABUF_MAXLEN, N_ABUF_RESIZABLE,
N_ABUF_DETACHED,
N_TA_INT8, N_TA_UINT8, N_TA_UINT8C, N_TA_INT16, N_TA_UINT16,
N_TA_INT32, N_TA_UINT32, N_TA_FLOAT32, N_TA_FLOAT64,
N_TA_BIGINT64, N_TA_BIGUINT64,
N_TA_SUBARRAY, N_TA_SET, N_TA_SLICE, N_TA_TAG,
N_ITER_CTOR, N_ITER_FROM, N_ITER_CONCAT, N_ITER_MAP, N_ITER_FILTER,
N_ITER_TAKE, N_ITER_DROP, N_ITER_FLATMAP, N_ITER_REDUCE, N_ITER_TOARRAY,
N_ITER_FOREACH, N_ITER_SOME, N_ITER_EVERY, N_ITER_FIND,
N_BIGINT_CTOR, N_BIGINT_ASINT, N_BIGINT_ASUINT,
N_TYPEDARRAY_CTOR, N_TA_FROM, N_TA_OF,
N_ARR_SHIFT, N_ARR_UNSHIFT,
N_DATE_SETYEAR, N_DATE_SETFULL, N_DATE_SETMONTH, N_DATE_SETDATE,
N_DATE_SETHOURS, N_DATE_SETMINS, N_DATE_SETSECS, N_DATE_SETMS,
N_DV_GETLEN, N_DV_GETOFF, N_ABUF_GETLEN,
N_TD_PDATE_CTOR, N_TD_PTIME_CTOR, N_TD_DURATION_CTOR, N_TD_INSTANT_CTOR,
N_TD_PDATE_FROM, N_TD_PTIME_FROM, N_TD_DURATION_FROM, N_TD_INSTANT_FROM,
N_TD_PDATE_ADD, N_TD_PDATE_SUB, N_TD_PDATE_WITH, N_TD_PDATE_UNTIL,
N_TD_PDATE_SINCE, N_TD_PTIME_ADD, N_TD_PTIME_SUB, N_TD_PTIME_WITH,
N_TD_PTIME_UNTIL, N_TD_PTIME_SINCE,
N_TD_EQUALS, N_TD_TOSTRING, N_TD_TOJSON, N_TD_VALUEOF, N_TD_COMPARE,
N_TD_PDATE_TOPDT, N_TD_PTIME_TOPDT, N_TD_GETISOFIELDS,
N_TD_DUR_NEGATED, N_TD_DUR_ABS, N_TD_DUR_WITH,
N_TD_NOW_INSTANT, N_TD_NOW_PDATE, N_TD_NOW_PTIME, N_TD_NOW_PDT,
N_TD_NOW_TZID, N_TD_NOW_ZDT,
N_TD_G_YEAR, N_TD_G_MONTH, N_TD_G_MONTHCODE, N_TD_G_DAY,
N_TD_G_DAYOFWEEK, N_TD_G_DAYOFYEAR, N_TD_G_WEEKOFYEAR, N_TD_G_DAYSINMONTH,
N_TD_G_DAYSINYEAR, N_TD_G_INLEAPYEAR, N_TD_G_ERA, N_TD_G_ERAYEAR,
N_TD_G_CALENDARID, N_TD_G_MONTHSINYEAR, N_TD_G_HOUR, N_TD_G_MINUTE,
N_TD_G_SECOND, N_TD_G_MS, N_TD_G_US, N_TD_G_NS,
N_TD_G_DAYSINWEEK, N_TD_G_YEAROFWEEK,
N_TD_G_SIGN, N_TD_G_BLANK, N_TD_G_YEARS, N_TD_G_MONTHS, N_TD_G_WEEKS,
N_TD_G_DAYS, N_TD_G_HOURS, N_TD_G_MINUTES, N_TD_G_SECONDS,
N_TD_G_MILLISECONDS, N_TD_G_MICROSECONDS, N_TD_G_NANOSECONDS,
N_TD_G_EPOCHMS, N_TD_G_EPOCHNS, N_TD_G_TIMEZONEID,
N_REGEX_CTOR, N_REGEX_TEST, N_REGEX_EXEC, N_REGEX_TOSTRING,
N_REG_GETG, N_REG_GETI, N_REG_GETM, N_REG_GETS, N_REG_GETU, N_REG_GETV,
N_REG_GETY, N_REG_GETD, N_REG_GETSOURCE, N_REG_GETFLAGS,
N_TD_PDT_CTOR, N_TD_PDT_FROM, N_TD_PDT_ADD, N_TD_PDT_SUB, N_TD_PDT_WITH,
N_TD_PDT_UNTIL, N_TD_PDT_SINCE, N_TD_PDT_TODATE, N_TD_PDT_TOTIME,
N_TD_PYM_CTOR, N_TD_PYM_FROM, N_TD_PYM_ADD, N_TD_PYM_SUB, N_TD_PYM_WITH,
N_TD_PYM_UNTIL, N_TD_PYM_SINCE, N_TD_PYM_TODATE,
N_TD_PMD_CTOR, N_TD_PMD_FROM, N_TD_PMD_WITH, N_TD_PMD_TODATE,
N_TD_ZDT_CTOR, N_TD_ZDT_FROM, N_TD_ZDT_ADD, N_TD_ZDT_SUB, N_TD_ZDT_WITH,
N_TD_ZDT_UNTIL, N_TD_ZDT_SINCE, N_TD_ZDT_TOINST, N_TD_ZDT_TODATE,
N_TD_ZDT_TOTIME, N_TD_ZDT_TOPDT,
N_TD_INST_ADD, N_TD_INST_SUB, N_TD_INST_UNTIL, N_TD_INST_SINCE,
N_TD_INST_ROUND, N_TD_PTIME_ROUND, N_TD_ZDT_ROUND, N_TD_DUR_ROUND,
N_TD_DUR_TOTAL, N_TD_DUR_ADD, N_TD_DUR_SUB, N_TD_PDATE_TOZDT,
N_TD_PDT_TOZDT, N_TD_TOLOCALE, N_TD_WITHCAL, N_TD_ZDT_WITHTZ, N_TD_PDT_ROUND,
N_TD_PDT_WITHPT, N_TD_ZDT_WITHPT,
N_TD_INST_FROMMS, N_TD_INST_FROMNS, N_TD_INST_TOZDTISO,
N_TD_ZDT_GETTZTRANS, N_TD_ZDT_STARTOFDAY, N_TD_PDATE_TOPYM,
N_TD_PDATE_TOPMD,
N_TD_G_OFFSETNS, N_TD_G_OFFSET, N_TD_G_HOURSINDAY,
N_SAB_CTOR, N_SAB_SLICE, N_SAB_GROW, N_SAB_MAXLEN, N_SAB_GROWABLE,
N_SAB_TAG, N_ATOMICS_ADD, N_ATOMICS_SUB, N_ATOMICS_AND,
N_ATOMICS_OR, N_ATOMICS_XOR, N_ATOMICS_EXCHANGE, N_ATOMICS_CMPXCHG,
N_ATOMICS_LOAD, N_ATOMICS_STORE, N_ATOMICS_ISLOCKFREE, N_ATOMICS_WAIT,
N_ATOMICS_NOTIFY, N_ATOMICS_WAITASYNC, N_ATOMICS_PAUSE,
N_INTL_GETCANON, N_INTL_SUPPORTEDVALUESOF,
N_DTF_CTOR, N_DTF_RESOLVED, N_DTF_GETFORMAT, N_DTF_FORMAT, N_DTF_PARTS,
N_DTF_RANGE, N_DTF_RANGEPARTS, N_DTF_SUPPORTED,
N_NF_CTOR, N_NF_RESOLVED, N_NF_GETFORMAT, N_NF_FORMAT, N_NF_PARTS, N_NF_SUPPORTED,
N_PLURAL_CTOR, N_PLURAL_SELECT, N_PLURAL_RESOLVED, N_PLURAL_SUPPORTED,
N_COLL_CTOR, N_COLL_COMPARE, N_COLL_RESOLVED, N_COLL_SUPPORTED,
N_LIST_CTOR, N_LIST_FORMAT, N_LIST_PARTS, N_LIST_RESOLVED, N_LIST_SUPPORTED,
N_RTF_CTOR, N_RTF_FORMAT, N_RTF_PARTS, N_RTF_RESOLVED, N_RTF_SUPPORTED,
N_SEG_CTOR, N_SEG_SEGMENT, N_SEG_RESOLVED, N_SEG_SUPPORTED,
N_DISP_CTOR, N_DISP_OF, N_DISP_RESOLVED, N_DISP_SUPPORTED,
N_DUR_CTOR, N_DUR_FORMAT, N_DUR_PARTS, N_DUR_RESOLVED, N_DUR_SUPPORTED,
N_LOCALE_CTOR, N_LOCALE_MAX, N_LOCALE_MIN, N_LOCALE_TOSTRING,
N_LOCALE_GETCAL, N_LOCALE_GETCOLL, N_LOCALE_GETHOUR, N_LOCALE_GETNUM,
N_LOCALE_GETTZ, N_LOCALE_GETTEXT, N_LOCALE_GETWEEK,
N_REG_D1, N_REG_D2, N_REG_D3, N_REG_D4, N_REG_D5, N_REG_D6, N_REG_D7,
N_REG_D8, N_REG_D9, N_REG_INPUT, N_REG_LAST, N_REG_LPAREN, N_REG_LEFT,
N_REG_RIGHT,
N_SYM_TOSTRING, N_SYM_VALUEOF, N_SYM_DESC,
N_STR_ANCHOR, N_STR_BIG, N_STR_BLINK, N_STR_BOLD, N_STR_FIXED,
N_STR_FONTCOLOR, N_STR_FONTSIZE, N_STR_ITALICS, N_STR_LINK, N_STR_SMALL,
N_STR_STRIKE, N_STR_SUB, N_STR_SUP,
N_DVIEW_CTOR, N_DV_GET8, N_DV_SET8, N_DV_GET16, N_DV_SET16, N_DV_GET32,
N_DV_SET32, N_DV_GETF32, N_DV_SETF32, N_DV_GETF64, N_DV_SETF64,
N_DV_GETB8, N_DV_SETB8, N_DV_GETB16, N_DV_SETB16, N_DV_GETB32, N_DV_SETB32,
N_DV_GETB64, N_DV_SETB64, N_DV_GETF16, N_DV_SETF16,
N_DV_GETBI64, N_DV_SETBI64, N_DV_GETBU64, N_DV_SETBU64,
N_DIRECTEVAL, N_DYNGET, N_DYNSET, N_DYNDEF, N_FUNC_HASINSTANCE,
N_PROPCOUNT, N_OBJ_DEFGETTER, N_OBJ_DEFSETTER, N_OBJ_LOOKGETTER,
N_OBJ_LOOKSETTER, N_OBJ_PROTOACC, N_ENCODEURI, N_ENCODECOMP, N_DECODEURI,
N_DECODECOMP, N_GISFINITE, N_GISNAN, N_CREATEREALM,
N_MATH_SIN, N_MATH_COS, N_MATH_TAN, N_MATH_ASIN, N_MATH_ACOS,
N_MATH_ATAN, N_MATH_ATAN2, N_MATH_EXP, N_MATH_LOG, N_MATH_LOG2,
N_MATH_LOG10, N_MATH_CBRT, N_MATH_HYPOT, N_MATH_TRUNC, N_MATH_SIGN,
N_MATH_CLZ32, N_MATH_IMUL, N_MATH_EXPM1, N_MATH_LOG1P, N_MATH_SINH,
N_MATH_COSH, N_MATH_TANH, N_MATH_ASINH, N_MATH_ACOSH, N_MATH_ATANH, N_MATH_FROUND,
N_MATH_SUMPRECISE, N_MATH_RANDOM, N_MATH_F16ROUND,
N_TA_GETLEN,
N_TA_GETBYTELEN, N_TA_GETBYTEOFF, N_TA_GETBUF, N_NUM_TOFIXED,
N_NUM_TOEXP, N_NUM_TOPREC, N_STR_ITER, N_BIGINT_TOSTRING,
N_NUM_ISINTEGER, N_NUM_ISSAFE, N_DATE_TOTEMPORALINSTANT, N_SYM_TOPRIM,
N_OBJ_GROUPBY, N_DATE_TOJSON, N_NUM_TOSTRING,
N_NF_RANGE, N_NF_RANGEPARTS, N_PLURAL_SELECTRANGE, N_SEG_CONTAINING,
N_TA_TOHEX, N_TA_SETFROMHEX, N_TA_FROMHEX, N_TA_TOB64,
N_TA_SETFROMB64, N_TA_FROMB64, N_REGEX_COMPILE,
N_REGEX_ESCAPE: con iota;

# Temporal instance classes (Obj.cls for OK_PLAIN instances)
TD_NONE, TD_PDATE, TD_PTIME, TD_DATETIME, TD_DURATION, TD_INSTANT,
TD_PYM, TD_PMD, TD_ZDT: con iota;

# Intl instance classes (Obj.cls); kept away from the Temporal values
IN_DTF: con 40;
IN_NF: con 41;
IN_COLL: con 42;
IN_PLURAL: con 43;
IN_LIST: con 44;
IN_RTF: con 45;
IN_SEG: con 46;
IN_DISP: con 47;
IN_DUR: con 48;
IN_LOCALE: con 49;

# typed array element kinds (Obj.takind); 0 is a plain array
TA_NONE, TA_INT8, TA_UINT8, TA_UINT8C, TA_INT16, TA_UINT16, TA_INT32,
TA_UINT32, TA_FLOAT32, TA_FLOAT64, TA_BIGINT64, TA_BIGUINT64: con iota;

# error object classes (Obj.etype); 0 is "not an error"
E_ERROR, E_TYPE, E_RANGE, E_REF, E_SYNTAX, E_EVAL, E_URI, E_TEST: con iota;

domroot: con "/n/dom";

# per-native properties (Function objects can carry their own)
nativeprops: array of ref JsRead->Obj;
natdel: array of int;
natname: array of string;
natlen: array of int;

getnatprop(id: int): ref JsRead->Obj
{
	if(id < 0 || id >= len nativeprops)
		return nil;
	if(nativeprops[id] == nil){
		o := ref JsRead->Obj;
		o.nkind = OK_PLAIN;
		nativeprops[id] = o;
	}
	return nativeprops[id];
}

setfprop(f: ref JsRead->Func, name: string, val: JsRead->V)
{
	i: int;
	for(i = 0; i < f.nprop; i++)
		if(f.props[i].name == name){
			f.props[i].val = val;
			return;
		}
	np := array[f.nprop + 1] of JsRead->Prop;
	for(i = 0; i < f.nprop; i++)
		np[i] = f.props[i];
	np[f.nprop] = JsRead->Prop(name, val, 0);
	f.props = np;
	f.nprop++;
}

getfprop(f: ref JsRead->Func, name: string): JsRead->V
{
	for(i := 0; i < f.nprop; i++)
		if(f.props[i].name == name)
			return f.props[i].val;
	if((name == "name" || name == "length") && isgoney(f, name))
		return mkundef();
	if(name == "name")
		return mkstr(f.name);
	if(name == "length")
		return mkint(f.ndef);
	return mkundef();
}

# one task type, four sources: timers, DOM events, fetch completions,
# and promise jobs (which stay inside the loop)
TK_TIMER, TK_EVENT, TK_FETCH, TK_JOB: con iota;

Task: adt {
	kind:	int;
	bad:	int;		# this is a rejection
	cb:	JsRead->V;	# callback (timer/event/job) or unused
	p:	JsRead->V;	# promise to settle (fetch/job)
	v:	JsRead->V;	# value (fetch body/job argument)
};

FetchJob: adt {
	url:	string;
	p:	JsRead->V;
};

timerch: chan of ref Task;
evch: chan of ref Task;
fetchch: chan of ref Task;
jobs:	list of ref Task;
pending: int;
live: int;
testfailed: int;
throwval: JsRead->V;
newtargetv: JsRead->V;
privcount: int;
curstrict: int;
setok: int;
defok: int;
uninitv: ref JsRead->Obj;
symdispose: JsRead->V;
symadispose: JsRead->V;
dsproto: ref JsRead->Obj;
adsproto: ref JsRead->Obj;
superrproto: ref JsRead->Obj;
wmapproto: ref JsRead->Obj;
wsetproto: ref JsRead->Obj;
errorproto: ref JsRead->Obj;
errprotos: array of ref JsRead->Obj;
constructing: int;
trace: int;
quiet: int;
symcount: int;
curop: int;
curpc: int;
curgobj: ref JsRead->Obj;
lastfield: string;
curg: ref G;
currr: ref JsRead->R;
moddir: string;
modspec: array of string;
modns: array of JsRead->V;
moderr: array of JsRead->V;
modloading: array of int;
moddefer: array of int;
moddone: array of int;
modmods: array of ref JsRead->Mod;
modn: int;
rootm: ref JsRead->Mod;
amblist: list of string;
gens: array of ref Frame;
ngen: int;
yieldval: JsRead->V;
tdpro: array of ref JsRead->Obj;
intlpro: array of ref JsRead->Obj;
intlns: ref JsRead->Obj;
rxinput: string;
rxlast: string;
rxlastparen: string;
rxleft: string;
textcap: string;
rxright: string;
temporalns: ref JsRead->Obj;
objproto: ref JsRead->Obj;
sabproto: ref JsRead->Obj;
regexproto: ref JsRead->Obj;
symproto: ref JsRead->Obj;
dvproto: ref JsRead->Obj;
iterproto: ref JsRead->Obj;
taproto: ref JsRead->Obj;
taprotos: array of ref JsRead->Obj;

tapcproto(id: int): JsRead->V
{
	k := id - N_TA_INT8;
	if(k >= 0 && k < 11 && taprotos[k] != nil)
		return mkobj(taprotos[k]);
	return mkobj(taproto);
}

abufproto: ref JsRead->Obj;
mapproto: ref JsRead->Obj;
setproto: ref JsRead->Obj;
arrproto: ref JsRead->Obj;

# IANA time zone table (/lib/tzdata, written by gen_tz.py)
tzfdb: ref Sys->FD;
tzfnames: array of string;
tzflnames: array of string;
tzfrecs: array of int;
tzfn: int;
tzfstate: int;
tzfbuf: array of byte;
tzflen: int;
tzlname: string;
tzlidx: int;
tzlalias: array of string;
tzlprim: array of string;
tzln: int;
tzlloaded: int;
mseed: big = big 20171019;
funcproto: ref JsRead->Obj;
boolproto: ref JsRead->Obj;
promiseproto: ref JsRead->Obj;
numproto: ref JsRead->Obj;
bigproto: ref JsRead->Obj;
strproto: ref JsRead->Obj;
dateproto: ref JsRead->Obj;

# internal errors are not catchable by JS: they carry a "vm:" prefix
vmabort(msg: string)
{
	sys->print("test: %s\n", msg);
	throwval = mkstr(msg);
	raise "vm:" + msg;
}
webbase: string;

mknative(id: int): JsRead->V
{
	v: JsRead->V;
	v.tag = VNATIVE;
	v.b = id;
	return v;
}

mkreal(r: real): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VREAL;
	v.r = r;
	return v;
}

mkstr(s: string): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VSTR;
	v.s = s;
	return v;
}

mkbool(b: int): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VBOOL;
	v.b = b;
	return v;
}

arityof(name: string): int
{
	if(name == "[Symbol.iterator]")
		return 0;
	if(name == "resolvedOptions" || name == "getCanonicalLocales" ||
	   name == "supportedValuesOf" || name == "DateTimeFormat" ||
	   name == "NumberFormat" || name == "Collator" || name == "PluralRules" ||
	   name == "ListFormat" || name == "RelativeTimeFormat" ||
	   name == "Segmenter" || name == "DurationFormat" ||
	   name == "getCalendars" || name == "getCollations" ||
	   name == "getHourCycles" || name == "getNumberingSystems" ||
	   name == "getTimeZones" || name == "getTextInfo" ||
	   name == "getWeekInfo" || name == "maximize" || name == "minimize")
		return 0;
	if(name == "parse" || name == "Proxy" ||
	   name == "revocable" || name == "slice" || name == "splice" ||
	   name == "copyWithin" || name == "toSpliced" ||
	   name == "with" || name == "substring" || name == "substr" ||
	   name == "replace" || name == "replaceAll")
		return 2;
	if(name == "pop" || name == "reverse" || name == "shift" ||
	   name == "toReversed" || name == "flat" || name == "keys" ||
	   name == "values" || name == "entries" ||
	   name == "toLocaleString" || name == "toString" ||
	   name == "transfer" || name == "transferToFixedLength" ||
	   name == "normalize" || name == "trimStart" || name == "trimEnd" ||
	   name == "trimLeft" || name == "trimRight" || name == "of" ||
	   name == "big" || name == "blink" || name == "bold" ||
	   name == "fixed" || name == "italics" || name == "small" ||
	   name == "strike" || name == "sub" || name == "sup")
		return 0;
	if(name == "stringify")
		return 3;
	if(name == "formatRange" || name == "formatRangeToParts")
		return 2;
	if(name == "Map" || name == "Set" || name == "WeakMap" ||
	   name == "WeakSet" || name == "Symbol" || name == "Iterator")
		return 0;
	if(name == "groupBy" || name == "DisplayNames")
		return 2;
	if(name == "adopt")
		return 2;
	if(name == "dispose" || name == "disposeAsync" || name == "move" ||
	   name == "toArray" || name == "toBase64" || name == "toHex")
		return 0;
	if(name == "asIntN" || name == "asUintN" || name == "hasOwn" ||
	   name == "is" || name == "setPrototypeOf" || name == "then" ||
	   name == "[Symbol.replace]" || name == "[Symbol.split]")
		return 2;
	if(name == "setInt8" || name == "setUint8" ||
	   name == "setInt16" || name == "setUint16" ||
	   name == "setInt32" || name == "setUint32" ||
	   name == "setBigInt64" || name == "setBigUint64" ||
	   name == "setFloat16" || name == "setFloat32" ||
	   name == "setFloat64")
		return 2;
	if(name == "Date")
		return 7;
	if(name == "SuppressedError")
		return 3;
	if(name == "DisposableStack" || name == "AsyncDisposableStack")
		return 0;
	if(name == "Int8Array" || name == "Uint8Array" ||
	   name == "Uint8ClampedArray" || name == "Int16Array" ||
	   name == "Uint16Array" || name == "Int32Array" ||
	   name == "Uint32Array" || name == "Float16Array" ||
	   name == "Float32Array" || name == "Float64Array" ||
	   name == "BigInt64Array" || name == "BigUint64Array")
		return 3;
	if(name == "compare" || name == "PlainYearMonth" ||
	   name == "PlainMonthDay" || name == "ZonedDateTime" ||
	   name == "atan2" || name == "hypot" || name == "imul" ||
	   name == "max" || name == "min" || name == "pow")
		return 2;
	if(name == "PlainDate" || name == "PlainDateTime")
		return 3;
	if(name == "Duration" || name == "PlainTime")
		return 0;
	if(name == "toLocaleString" || name == "toPlainDate" ||
	   name == "toPlainTime" || name == "toPlainDateTime" ||
	   name == "withPlainTime" || name == "toInstant" ||
	   name == "negated" || name == "instant" ||
	   name == "plainDateISO" || name == "plainTimeISO" ||
	   name == "timeZoneId" || name == "zonedDateTimeISO")
		return 0;
	if(len name > 4 && name[0:4] == "get ")
		return 0;
	if(name == "__defineGetter__" || name == "__defineSetter__")
		return 2;
	if(name == "[Symbol.toStringTag]" || name == "get global" ||
	   name == "get ignoreCase" || name == "get multiline" ||
	   name == "get dotAll" || name == "get unicode" ||
	   name == "get unicodeSets" || name == "get sticky" ||
	   name == "get hasIndices" || name == "get source" ||
	   name == "get flags")
		return 0;
	if(name == "setFullYear" || name == "setUTCFullYear")
		return 3;
	if(name == "setHours" || name == "setUTCHours")
		return 4;
	if(name == "setMinutes" || name == "setUTCMinutes")
		return 3;
	if(name == "setMonth" || name == "setUTCMonth" ||
	   name == "setSeconds" || name == "setUTCSeconds")
		return 2;
	if(name == "UTC")
		return 7;
	if(name == "getDate" || name == "getDay" || name == "getFullYear" ||
	   name == "getHours" || name == "getMilliseconds" ||
	   name == "getMinutes" || name == "getMonth" || name == "getSeconds" ||
	   name == "getUTCDate" || name == "getUTCDay" ||
	   name == "getUTCFullYear" || name == "getUTCHours" ||
	   name == "getUTCMilliseconds" || name == "getUTCMinutes" ||
	   name == "getUTCMonth" || name == "getUTCSeconds" ||
	   name == "getTimezoneOffset" || name == "getYear" ||
	   name == "toDateString" || name == "toTimeString" ||
	   name == "toLocaleDateString" || name == "toLocaleTimeString" ||
	   name == "toUTCString" || name == "toGMTString")
		return 0;
	if(name == "clear" || name == "entries" || name == "keys" ||
	   name == "values" || name == "size" || name == "toString" ||
	   name == "valueOf" || name == "toISOString" || name == "toJSON" ||
	   name == "getTime" || name == "now" || name == "isArray" ||
	   name == "parse" || name == "construct")
		return 0;
	if(name == "defineProperty" || name == "defineProperties" ||
	   name == "getOwnPropertyDescriptor" || name == "apply" ||
	   name == "create" || name == "assign" ||
	   name == "set" || name == "construct" || name == "get" ||
	   name == "sameValue" || name == "compareArray")
		return 2;
	return 1;
}

# remember a native's name the first time it is handed out
nat(name: string, id: int): JsRead->V
{
	if(name == "constructor")
		return mknative(id);
	if(id >= 0 && id < len natname && natname[id] == ""){
		natname[id] = name;
		if(natlen[id] < 0)
			natlen[id] = arityof(name);
	}
	return mknative(id);
}

# getter on Intl.Locale.prototype: name is "get <prop>"
mklget(name: string): JsRead->V
{
	bo := ref JsRead->Obj;
	bo.nkind = OK_BOUND;
	bo.tstr = "localeget";
	bo.boxed = "get " + name;
	bo.nelem = 0;
	return mkobj(bo);
}

# iterator into a dense list (Promise combinators)
collectiter(v: JsRead->V): ref JsRead->Obj
{
	out := newlist();
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_LIST)
		return v.o;
	if(v.tag == JsRead->VSTR){
		for(i := 0; i < len v.s; i++)
			listpush(out, mkstr(v.s[i:i+1]));
		return out;
	}
	if(v.tag == JsRead->VOBJ || v.tag == JsRead->VFUNC){
		iv := getprop(v, "@@iterator");
		if(iv.tag == JsRead->VFUNC || iv.tag == VNATIVE){
			it := callv(curg, currr, iv, v, nil);
			nv := getprop(it, "next");
			for(;;){
				r := callv(curg, currr, nv, it, nil);
				if(truthy(getprop(r, "done")))
					break;
				listpush(out, getprop(r, "value"));
			}
			return out;
		}
	}
	typethrow("value is not iterable");
	return out;
}

setrec_has(g: ref G, rr: ref JsRead->R, av: JsRead->V,
           hf: JsRead->V, v: JsRead->V): int
{
	one2 := array[1] of JsRead->V;
	one2[0] = v;
	return truthy(callv(g, rr, hf, av, one2));
}

setloc_has(o: ref JsRead->Obj, v: JsRead->V): int
{
	for(j := 0; j < o.nelem; j++)
		if(veq(o.elems[j], v))
			return 1;
	return 0;
}

# resource stack helpers
ds_entry(v: JsRead->V, m: JsRead->V): JsRead->V
{
	e := newlist();
	listpush(e, v);
	listpush(e, m);
	return mkobj(e);
}

ds_push(o: ref JsRead->Obj, v: JsRead->V, m: JsRead->V)
{
	el := getplain(o, "@@dse");
	if(el.tag != JsRead->VOBJ)
		return;
	listpush(el.o, ds_entry(v, m));
}

ds_throw_chain(e: JsRead->V, errv: JsRead->V): JsRead->V
{
	se := mkerr(E_ERROR, "");
	if(se.tag != JsRead->VOBJ)
		return errv;
	setplain(se.o, "name", mkstr("SuppressedError"));
	setplain(se.o, "error", e);
	setplain(se.o, "suppressed", errv);
	if(superrproto != nil)
		se.o.proto = superrproto;
	return se;
}

ds_dispose(o: ref JsRead->Obj, async: int): JsRead->V
{
	if(getplain(o, "@@dsp").tag != JsRead->VUNDEF &&
	   truthy(getplain(o, "@@dsp")))
		return mkundef();
	setplain(o, "@@dsp", mkbool(1));
	el := getplain(o, "@@dse");
	errv := mkundef();
	if(el.tag == JsRead->VOBJ){
		er := el.o;
		for(i := er.nelem - 1; i >= 0; i--){
			e := er.elems[i];
			if(e.tag != JsRead->VOBJ || e.o.nkind != OK_LIST)
				continue;
			vv := e.o.elems[0];
			mv := e.o.elems[1];
			{
				onea := array[1] of JsRead->V;
				onea[0] = vv;
				callv(curg, currr, mv, mkundef(), onea);
			} exception ex {
			"js: throw" =>
				if(errv.tag == JsRead->VUNDEF)
					errv = throwval;
				else
					errv = ds_throw_chain(throwval, errv);
			* =>
				raise ex;
			}
		}
	}
	if(errv.tag != JsRead->VUNDEF){
		throwval = errv;
		raise "js: throw";
	}
	return mkundef();
}

fa_finish(S: ref JsRead->Obj)
{
	outv := getplain(S, "@@out");
	ctor := getplain(S, "@@ctor");
	p := getplain(S, "@@p");
	r: JsRead->V;
	if(ctor.tag == VNATIVE && ctor.b == N_ARRAY_CTOR)
		r = outv;
	else{
		r = constructv(curg, currr, ctor, mkundef(), nil);
		if(outv.tag == JsRead->VOBJ)
			for(i := 0; i < outv.o.nelem; i++){
				setprop(r, sys->sprint("%d", i),
					outv.o.elems[i]);
			}
		if(outv.tag == JsRead->VOBJ)
			setprop(r, "length", mkint(outv.o.nelem));
	}
	resolvep(p, r);
}

fa_reject(S: ref JsRead->Obj, v: JsRead->V)
{
	ait := getplain(S, "@@ait");
	if(ait.tag == JsRead->VOBJ || ait.tag == JsRead->VFUNC){
		rv := getprop(ait, "return");
		if(rv.tag == JsRead->VFUNC || rv.tag == VNATIVE ||
		   (rv.tag == JsRead->VOBJ && rv.o.nkind == OK_BOUND)){
			{
				callv(curg, currr, rv, ait, nil);
			} exception ex {
			* =>
				;
			}
		}
		setplain(S, "@@ait", mkundef());
	}
	rejectp(getplain(S, "@@p"), v);
}

# run one step; returns 0 when it must wait asynchronously
fa_step(g: ref G, rr: ref JsRead->R, S: ref JsRead->Obj)
{
	vals := getplain(S, "@@vals");
	mf := getplain(S, "@@map");
	tv := getplain(S, "@@this");
	outv := getplain(S, "@@out");
	for(;;){
		if(vals.tag != JsRead->VOBJ || outv.tag != JsRead->VOBJ){
			fa_finish(S);
			return;
		}
		idx := int numval(getplain(S, "@@idx"));
		if(idx >= vals.o.nelem){
			fa_finish(S);
			return;
		}
		setplain(S, "@@idx", mkint(idx + 1));
		v := vals.o.elems[idx];
		if(mf.tag == JsRead->VFUNC || mf.tag == VNATIVE ||
		   (mf.tag == JsRead->VOBJ && mf.o.nkind == OK_BOUND)){
			two := array[2] of JsRead->V;
			two[0] = v;
			two[1] = mkint(idx);
			v = callv(g, rr, mf, tv, two);
		}
		# await a thenable
		th := mkundef();
		isp := 0;
		if(v.tag == JsRead->VOBJ){
			if(v.o.nkind == OK_PROMISE){
				th = v;
				isp = 1;
			}else
				th = getprop(v, "then");
		}
		if(isp || (th.tag != JsRead->VUNDEF &&
		   (th.tag == JsRead->VFUNC || th.tag == VNATIVE ||
		    (th.tag == JsRead->VOBJ && th.o.nkind == OK_BOUND)))){
			onf := bindfn(mknative(N_FA_VAL), mkobj(S));
			onr := bindfn(mknative(N_FA_REJ), mkobj(S));
			if(v.tag == JsRead->VOBJ && v.o.nkind == OK_PROMISE)
				attach(v, onf, onr, mkundef());
			else{
				two := array[2] of JsRead->V;
				two[0] = onf;
				two[1] = onr;
				callv(g, rr, th, v, two);
			}
			return;
		}
		listpush(outv.o, v);
	}
}

fa_await_step(g: ref G, rr: ref JsRead->R, S: ref JsRead->Obj,
              v: JsRead->V)
{
	mf := getplain(S, "@@map");
	tv := getplain(S, "@@this");
	outv := getplain(S, "@@out");
	idx := int numval(getplain(S, "@@idx"));
	setplain(S, "@@idx", mkint(idx + 1));
	if(mf.tag == JsRead->VFUNC || mf.tag == VNATIVE ||
	   (mf.tag == JsRead->VOBJ && mf.o.nkind == OK_BOUND)){
		two := array[2] of JsRead->V;
		two[0] = v;
		two[1] = mkint(idx);
		v = callv(g, rr, mf, tv, two);
	}
	th := mkundef();
	isp := 0;
	if(v.tag == JsRead->VOBJ){
		if(v.o.nkind == OK_PROMISE){
			th = v;
			isp = 1;
		}else
			th = getprop(v, "then");
	}
	if(isp || (th.tag != JsRead->VUNDEF &&
	   (th.tag == JsRead->VFUNC || th.tag == VNATIVE ||
	    (th.tag == JsRead->VOBJ && th.o.nkind == OK_BOUND)))){
		onf := bindfn(mknative(N_FA_VAL), mkobj(S));
		onr := bindfn(mknative(N_FA_REJ), mkobj(S));
		if(isp)
			attach(v, onf, onr, mkundef());
		else{
			two := array[2] of JsRead->V;
			two[0] = onf;
			two[1] = onr;
			callv(g, rr, th, v, two);
		}
		return;
	}
	if(outv.tag == JsRead->VOBJ)
		listpush(outv.o, v);
	fa_anext(g, rr, S);
}

fa_anext(g: ref G, rr: ref JsRead->R, S: ref JsRead->Obj)
{
	ait := getplain(S, "@@ait");
	nv := getprop(ait, "next");
	res := callv(g, rr, nv, ait, nil);
	th := mkundef();
	if(res.tag == JsRead->VOBJ && res.o.nkind == OK_PROMISE)
		th = res;
	else if(res.tag == JsRead->VOBJ)
		th = getprop(res, "then");
	if(th.tag == JsRead->VOBJ && th.o.nkind == OK_PROMISE){
		onf := bindfn(mknative(N_FA_ASTEP), mkobj(S));
		onr := bindfn(mknative(N_FA_REJ), mkobj(S));
		attach(res, onf, onr, mkundef());
		return;
	}
	if(th.tag == JsRead->VFUNC || th.tag == VNATIVE){
		onf := bindfn(mknative(N_FA_ASTEP), mkobj(S));
		onr := bindfn(mknative(N_FA_REJ), mkobj(S));
		two := array[2] of JsRead->V;
		two[0] = onf;
		two[1] = onr;
		callv(g, rr, th, res, two);
		return;
	}
	# synchronous result
	if(res.tag != JsRead->VOBJ){
		typethrow("iterator result is not an object");
		return;
	}
	if(truthy(getprop(res, "done"))){
		fa_finish(S);
		return;
	}
	fa_await_step(g, rr, S, getprop(res, "value"));
}

# OrdinarySet for one array element: an inherited accessor setter runs
# instead of creating an own element; returns 1 when it did
arrprotoprop(recv: JsRead->V, i: int, v: JsRead->V): int
{
	if(recv.tag != JsRead->VOBJ)
		return 0;
	o := recv.o;
	nm := elemkey(i);
	q := o.proto;
	for(depth := 0; q != nil && depth < 31; depth++){
		pv := getplain(q, nm);
		if(pv.tag == JsRead->VOBJ && pv.o.nkind == OK_ACCESSOR){
			sv := pv.o.sfn;
			if(sv.tag == JsRead->VFUNC || sv.tag == VNATIVE)
				callv(curg, currr, sv, recv,
					array[1] of {* => v});
			else
				typethrow("property has no setter");
			return 1;
		}
		if(pv.tag != JsRead->VUNDEF)
			return 0;
		q = q.proto;
	}
	return 0;
}

# mutators perform Set(..., true): fail on frozen objects and read-only length
arrmutcheck(recv: JsRead->V)
{
	if(recv.tag != JsRead->VOBJ)
		typethrow("cannot set property on a primitive value");
	o := recv.o;
	if(o.frozen != 0)
		typethrow("object is not extensible");
	if(o.nkind == OK_LIST){
		if((pfget(o, "@@length") & P_NONWRITE) != 0)
			typethrow("array length is not writable");
	}else if(hasplain(o, "length") &&
	        (pfget(o, "length") & P_NONWRITE) != 0)
		typethrow("length is not writable");
}

# Array mutators on generic array-like objects (plain objects)
ismut(id: int): int
{
	if(id == N_ARR_PUSH || id == N_ARR_POP || id == N_ARR_SHIFT ||
	   id == N_ARR_UNSHIFT || id == N_ARR_SPLICE ||
	   id == N_ARR_FILL || id == N_ARR_COPYWITHIN ||
	   id == N_ARR_SORT || id == N_ARR_REVERSE)
		return 1;
	return 0;
}

array_mutator(id: int, recv: JsRead->V, argv: array of JsRead->V): JsRead->V
{
	arrmutcheck(recv);
	n := alenv(recv);
	one := array[1] of JsRead->V;
	gv: JsRead->V;
	gv = mkundef();
	i: int;
	j: int;
	k: int;
	if(id == N_ARR_PUSH){
		k := 0;
		if(argv != nil)
			k = len argv;
		for(i = 0; i < k; i++)
			setindex(recv, mkint(n + i), argv[i]);
		setprop(recv, "length", mkint(n + k));
		return mkint(n + k);
	}
	if(id == N_ARR_POP){
		if(n == 0){
			setprop(recv, "length", mkint(0));
			return mkundef();
		}
		gv = getindex(recv, mkint(n - 1));
		arrmutcheck(recv);
		delprop(recv, mkstr(sys->sprint("%d", n - 1)));
		setprop(recv, "length", mkint(n - 1));
		return gv;
	}
	if(id == N_ARR_SHIFT){
		if(n == 0){
			setprop(recv, "length", mkint(0));
			return mkundef();
		}
		gv = getindex(recv, mkint(0));
		arrmutcheck(recv);
		for(i = 1; i < n; i++){
			ik := sys->sprint("%d", i);
			if(tapresent(recv, ik))
				setindex(recv, mkint(i - 1),
					getindex(recv, mkint(i)));
			else
				delprop(recv,
					mkstr(sys->sprint("%d", i - 1)));
		}
		delprop(recv, mkstr(sys->sprint("%d", n - 1)));
		setprop(recv, "length", mkint(n - 1));
		return gv;
	}
	if(id == N_ARR_UNSHIFT){
		k := 0;
		if(argv != nil)
			k = len argv;
		for(i = n - 1; i >= 0; i--){
			ik := sys->sprint("%d", i);
			if(tapresent(recv, ik))
				setindex(recv, mkint(i + k),
					getindex(recv, mkint(i)));
			else
				delprop(recv, mkstr(
					sys->sprint("%d", i + k)));
		}
		for(i = 0; i < k; i++)
			setindex(recv, mkint(i), argv[i]);
		setprop(recv, "length", mkint(n + k));
		return mkint(n + k);
	}
	if(id == N_ARR_REVERSE){
		for(i = 0; i < n / 2; i++){
			j = n - 1 - i;
			iok := tapresent(recv, sys->sprint("%d", i));
			jok := tapresent(recv, sys->sprint("%d", j));
			iv := getindex(recv, mkint(i));
			jv := getindex(recv, mkint(j));
			if(jok)
				setindex(recv, mkint(i), jv);
			else
				delprop(recv, mkstr(sys->sprint("%d", i)));
			if(iok)
				setindex(recv, mkint(j), iv);
			else
				delprop(recv, mkstr(sys->sprint("%d", j)));
		}
		return recv;
	}
	if(id == N_ARR_FILL){
		v := argat(argv, 0);
		lo := 0;
		hi := n;
		if(argv != nil && len argv >= 2)
			lo = tointarg(argv[1], 0);
		if(argv != nil && len argv >= 3)
			hi = tointarg(argv[2], n);
		if(lo < 0)
			lo += n;
		if(hi < 0)
			hi += n;
		if(lo < 0)
			lo = 0;
		if(hi > n)
			hi = n;
		for(i = lo; i < hi; i++)
			setindex(recv, mkint(i), v);
		return recv;
	}
	if(id == N_ARR_COPYWITHIN){
		tgt := tointarg(argat(argv, 0), 0);
		src := tointarg(argat(argv, 1), 0);
		hi := n;
		if(argv != nil && len argv >= 3)
			hi = tointarg(argv[2], n);
		if(tgt < 0)
			tgt += n;
		if(src < 0)
			src += n;
		if(hi < 0)
			hi += n;
		if(src < 0)
			src = 0;
		if(tgt < 0)
			tgt = 0;
		if(hi > n)
			hi = n;
		cnt := hi - src;
		if(cnt > n - tgt)
			cnt = n - tgt;
		if(cnt <= 0)
			return recv;
		if(src < tgt && tgt < src + cnt){
			for(k = cnt - 1; k >= 0; k--)
				setindex(recv, mkint(tgt + k),
					getindex(recv, mkint(src + k)));
		}else{
			for(k = 0; k < cnt; k++)
				setindex(recv, mkint(tgt + k),
					getindex(recv, mkint(src + k)));
		}
		return recv;
	}
	if(id == N_ARR_SORT){
		cmp := mkundef();
		if(argv != nil && len argv >= 1)
			cmp = argv[0];
		if(cmp.tag != JsRead->VUNDEF && !callable(cmp))
			typethrow("comparator is not a function");
		vals := newlist();
		for(i = 0; i < n; i++){
			if(!tapresent(recv, sys->sprint("%d", i)))
				continue;
			vv0 := getindex(recv, mkint(i));
			if(vv0.tag == JsRead->VUNDEF)
				continue;
			listpush(vals, vv0);
		}
		for(i = 1; i < vals.nelem; i++){
			v := vals.elems[i];
			j := i - 1;
			while(j >= 0){
				c := 0;
				if(cmp.tag == JsRead->VFUNC ||
				   cmp.tag == VNATIVE){
					two := array[2] of JsRead->V;
					two[0] = vals.elems[j];
					two[1] = v;
					c = int numval(callv(curg,
						currr, cmp, mkundef(),
						two));
				}else
					c = strcmp2(strval(toprim(curg,
						currr, vals.elems[j],
						"string")),
						strval(toprim(curg,
						currr, v, "string")));
				if(c <= 0)
					break;
				vals.elems[j+1] = vals.elems[j];
				j--;
			}
			vals.elems[j+1] = v;
		}
		for(i = 0; i < n; i++){
			if(i < vals.nelem)
				setindex(recv, mkint(i), vals.elems[i]);
			else
				delprop(recv, mkstr(sys->sprint("%d", i)));
		}
		return recv;
	}
	if(id == N_ARR_SPLICE){
		st := tointarg(argat(argv, 0), 0);
		ni := 0;
		if(argv != nil && len argv > 2)
			ni = len argv - 2;
		if(st < 0)
			st += n;
		if(st < 0)
			st = 0;
		if(st > n)
			st = n;
		dc := n - st;
		if(argv != nil && len argv >= 2){
			dc = tointarg(argv[1], 0);
			if(dc < 0)
				dc = 0;
			if(dc > n - st)
				dc = n - st;
		}
		rem := newlist();
		for(i = 0; i < dc; i++)
			listpush(rem, getindex(recv, mkint(st + i)));
		if(ni < dc){
			for(i = st; i < n - dc; i++)
				setindex(recv, mkint(i + ni),
					getindex(recv, mkint(i + dc)));
			for(i = n; i > n - dc + ni; i--)
				delprop(recv, mkstr(
					sys->sprint("%d", i - 1)));
		}else if(ni > dc){
			for(i = n - dc; i > st; i--)
				setindex(recv, mkint(i - 1 + ni - dc),
					getindex(recv, mkint(i - 1)));
		}
		for(i = 0; i < ni; i++)
			setindex(recv, mkint(st + i), argv[i + 2]);
		setprop(recv, "length", mkint(n - dc + ni));
		return mkobj(rem);
	}
	return mkundef();
}

zip_pad(st: ref JsRead->Obj, i: int): JsRead->V
{
	padl := st.elems[4].o;
	padit := st.elems[5];
	pdone := int numval(st.elems[6]);
	while(i >= padl.nelem && pdone == 0 &&
	      (padit.tag == JsRead->VOBJ || padit.tag == JsRead->VFUNC)){
		nv := getprop(padit, "next");
		if(nv.tag != JsRead->VFUNC && nv.tag != VNATIVE){
			pdone = 1;
			break;
		}
		res := callv(curg, currr, nv, padit, nil);
		if(res.tag != JsRead->VOBJ){
			pdone = 1;
			break;
		}
		if(truthy(getprop(res, "done"))){
			pdone = 1;
			break;
		}
		listpush(padl, getprop(res, "value"));
	}
	st.elems[6] = mkint(pdone);
	if(i < padl.nelem)
		return padl.elems[i];
	return mkundef();
}

callable(v: JsRead->V): int
{
	if(v.tag == JsRead->VFUNC || v.tag == VNATIVE)
		return 1;
	if(v.tag == JsRead->VOBJ &&
	   (v.o.nkind == OK_BOUND || v.o.nkind == OK_PROXY))
		return 1;
	return 0;
}

newpromisecap(cv: JsRead->V): (JsRead->V, JsRead->V, JsRead->V)
{
	cap := ref JsRead->Obj;
	cap.nkind = OK_PLAIN;
	ex := bindfn(mknative(N_PROMISECAP_EXEC), mkobj(cap));
	one := array[1] of JsRead->V;
	one[0] = ex;
	pv := constructv(curg, currr, cv, mkundef(), one);
	resv := getplain(cap, "resolve");
	rejv := getplain(cap, "reject");
	if(!callable(resv))
		typethrow("resolve is not a function");
	if(!callable(rejv))
		typethrow("reject is not a function");
	return (pv, resv, rejv);
}

combsub(pv: JsRead->V, onf: JsRead->V, onr: JsRead->V)
{
	if(pv.tag == JsRead->VOBJ && pv.o.nkind == OK_PROMISE){
		attach(pv, onf, onr, mkundef());
		return;
	}
	th := getprop(pv, "then");
	if(th.tag == JsRead->VFUNC || th.tag == VNATIVE){
		two := array[2] of JsRead->V;
		two[0] = onf;
		two[1] = onr;
		callv(curg, currr, th, pv, two);
	}else{
		one := array[1] of JsRead->V;
		one[0] = pv;
		callv(curg, currr, onf, mkundef(), one);
	}
}

comb_settle(S: ref JsRead->Obj, idx: int, val: JsRead->V, ok: int)
{
	if(S.nelem <= 0)
		return;
	resv := getplain(S, "@@res");
	rejv := getplain(S, "@@rej");
	one := array[1] of JsRead->V;
	case S.etype {
	1 =>
		if(ok){
			setindex(S.sfn, mkint(idx), val);
			S.nelem--;
			if(S.nelem == 0){
				one[0] = S.sfn;
				callv(curg, currr, resv, mkundef(), one);
			}
		}else{
			one[0] = val;
			callv(curg, currr, rejv, mkundef(), one);
			S.nelem = 0;
		}
	2 =>
		one[0] = val;
		if(ok)
			callv(curg, currr, resv, mkundef(), one);
		else
			callv(curg, currr, rejv, mkundef(), one);
		S.nelem = 0;
	3 =>
		st := ref JsRead->Obj;
		st.nkind = OK_PLAIN;
		if(ok){
			setplain(st, "status", mkstr("fulfilled"));
			setplain(st, "value", val);
		}else{
			setplain(st, "status", mkstr("rejected"));
			setplain(st, "reason", val);
		}
		setindex(S.sfn, mkint(idx), mkobj(st));
		S.nelem--;
		if(S.nelem == 0){
			one[0] = S.sfn;
			callv(curg, currr, resv, mkundef(), one);
		}
	4 =>
		if(ok){
			one[0] = val;
			callv(curg, currr, resv, mkundef(), one);
			S.nelem = 0;
		}else{
			listpush(S.gfn.o, val);
			S.nelem--;
			if(S.nelem == 0){
				one[0] = mkerr(E_ERROR,
					"All promises were rejected");
				callv(curg, currr, rejv, mkundef(), one);
			}
		}
	}
}

# TDZ sentinel test
isuninit(v: JsRead->V): int
{
	return v.tag == JsRead->VOBJ && v.o == uninitv;
}

# fresh `this` for a super() call: prototype comes from new.target
# prototype from new.target for built-in constructors
subproto(): ref JsRead->Obj
{
	if(newtargetv.tag == JsRead->VFUNC ||
	   newtargetv.tag == VNATIVE){
		pv := getprop(newtargetv, "prototype");
		if(pv.tag == JsRead->VOBJ && pv.o.nkind == OK_PLAIN)
			return pv.o;
	}
	return nil;
}

newthis(): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_PLAIN;
	nt := newtargetv;
	pv: JsRead->V;
	pv = mkundef();
	if(nt.tag == JsRead->VFUNC)
		pv = getfprop(nt.f, "prototype");
	else if(nt.tag == JsRead->VOBJ && nt.o.nkind == OK_SUPER){
		kit := nt.o.pval;
		if(kit.tag == JsRead->VFUNC)
			pv = getfprop(kit.f, "prototype");
	}else if(nt.tag == JsRead->VOBJ &&
	   nt.o.nkind == OK_PROXY && nt.o.pval.tag == JsRead->VFUNC)
		pv = getfprop(nt.o.pval.f, "prototype");
	if(pv.tag == JsRead->VOBJ)
		o.proto = pv.o;
	return mkobj(o);
}

# a native bound to an explicit property name (aliases share an opcode)
mkn(id: int, name: string): JsRead->V
{
	v := mknative(id);
	if(name != ""){
		v.s = name;
		if(id >= 0 && id < len natname && natname[id] == "")
			natname[id] = name;
	}
	return v;
}

mkobj(o: ref JsRead->Obj): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VOBJ;
	v.o = o;
	return v;
}

# each async operation is a proc parked in the runtime
timerproc(t: ref Task)
{
	sys->sleep(0);		# placeholder, replaced below
	timerch <-= t;
}

evproc(path: string, cb: JsRead->V)
{
	fd := sys->open(path, Sys->OREAD);
	if(fd == nil){
		sys->print("jsvm: event open %s: %r\n", path);
		return;
	}
	if(trace)
		sys->print("jsvm: event listener on %s\n", path);
	buf := array[256] of byte;
	for(;;){
		n := sys->read(fd, buf, len buf);
		if(trace)
			sys->print("jsvm: event read %s -> %d\n", path, n);
		if(n <= 0)
			break;
		t := ref Task;
		t.kind = TK_EVENT;
		t.cb = cb;
		if(trace)
			sys->print("evproc sending event\n");
		evch <-= t;
	}
}

fetchproc(j: ref FetchJob)
{
	(body, ok) := webget(j.url);
	t := ref Task;
	t.kind = TK_FETCH;
	t.p = j.p;
	if(ok){
		o := ref JsRead->Obj;
		o.nkind = OK_RESP;
		o.boxed = body;
		t.v = mkobj(o);
	}else{
		t.bad = 1;
		t.v = mkstr("fetch failed");
	}
	fetchch <-= t;
}

# ---------- promises ----------

newpromise(): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_PROMISE;
	if(promiseproto != nil)
		o.proto = promiseproto;
	return mkobj(o);
}

enqueue(f: JsRead->V, val: JsRead->V, deriv: JsRead->V, bad: int)
{
	t := ref Task;
	t.kind = TK_JOB;
	t.bad = bad;
	t.cb = f;
	t.v = val;
	t.p = deriv;
	if(jobs == nil)
		jobs = t :: nil;
	else{
		rev: list of ref Task = nil;
		for(l := jobs; l != nil; l = tl l)
			rev = hd l :: rev;
		out: list of ref Task = t :: nil;
		for(l = rev; l != nil; l = tl l)
			out = hd l :: out;
		jobs = out;
	}
}

attach(src: JsRead->V, onf: JsRead->V, onr: JsRead->V, deriv: JsRead->V)
{
	if(src.tag != JsRead->VOBJ || src.o.nkind != OK_PROMISE){
		enqueue(onf, src, deriv, 0);
		return;
	}
	if(src.o.pstate != 0){
		if(src.o.pstate == 1)
			enqueue(onf, src.o.pval, deriv, 0);
		else
			enqueue(onr, src.o.pval, deriv, 1);
		return;
	}
	n := src.o.nthen;
	nt := array[n+1] of JsRead->Then;
	for(i := 0; i < n; i++)
		nt[i] = src.o.thens[i];
	nt[n] = JsRead->Then(onf, onr, deriv);
	src.o.thens = nt;
	src.o.nthen = n + 1;
}

resolvep(p: JsRead->V, v: JsRead->V)
{
	if(p.tag != JsRead->VOBJ || p.o.nkind != OK_PROMISE || p.o.pstate != 0)
		return;
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_PROMISE){
		if(v.o.pstate == 1){
			resolvep(p, v.o.pval);
			return;
		}
		if(v.o.pstate == 2){
			rejectp(p, v.o.pval);
			return;
		}
		attach(v, mkundef(), mkundef(), p);
		return;
	}
	if(v.tag == JsRead->VOBJ){
		tv := getprop(v, "then");
		if(tv.tag == JsRead->VFUNC || tv.tag == VNATIVE){
			two := array[2] of JsRead->V;
			two[0] = mkasyncp(-1, p, 4);
			two[1] = mkasyncp(-1, p, 5);
			{
				callv(curg, currr, tv, v, two);
			} exception e {
			"*" =>
				rejectp(p, throwval);
				throwval.tag = JsRead->VUNDEF;
			}
			return;
		}
	}
	p.o.pstate = 1;
	p.o.pval = v;
	n := p.o.nthen;
	ts := p.o.thens;
	p.o.nthen = 0;
	for(i := 0; i < n; i++)
		enqueue(ts[i].onf, v, ts[i].deriv, 0);
}

# fulfill without the thenable lookup (a deferred namespace must not
# evaluate itself just because the host resolves the import promise)
fulfillp(p: JsRead->V, v: JsRead->V)
{
	if(p.tag != JsRead->VOBJ || p.o.nkind != OK_PROMISE || p.o.pstate != 0)
		return;
	p.o.pstate = 1;
	p.o.pval = v;
	n := p.o.nthen;
	ts := p.o.thens;
	p.o.nthen = 0;
	for(i := 0; i < n; i++)
		enqueue(ts[i].onf, v, ts[i].deriv, 0);
}

rejectp(p: JsRead->V, v: JsRead->V)
{
	if(p.tag != JsRead->VOBJ || p.o.nkind != OK_PROMISE || p.o.pstate != 0)
		return;
	p.o.pstate = 2;
	p.o.pval = v;
	n := p.o.nthen;
	ts := p.o.thens;
	p.o.nthen = 0;
	for(i := 0; i < n; i++)
		enqueue(ts[i].onr, v, ts[i].deriv, 1);
}

promisespecies(thisv: JsRead->V): JsRead->V
{
	def := getg(curg, "Promise");
	cv := getprop(thisv, "constructor");
	if(cv.tag == JsRead->VUNDEF)
		return def;
	if(!callable(cv))
		typethrow("constructor is not an object");
	sp := getprop(cv, "@@species");
	if(sp.tag == JsRead->VUNDEF || sp.tag == JsRead->VNULL)
		return def;
	if(!callable(sp))
		typethrow("species is not a constructor");
	return sp;
}

thenp(src: JsRead->V, onf: JsRead->V, onr: JsRead->V): JsRead->V
{
	d := newpromise();
	attach(src, onf, onr, d);
	return d;
}

thenp2(src: JsRead->V, onf: JsRead->V, onr: JsRead->V,
       thisv: JsRead->V): JsRead->V
{
	cv := promisespecies(thisv);
	def := getg(curg, "Promise");
	d: JsRead->V;
	if(cv.tag == VNATIVE && def.tag == VNATIVE && cv.b == def.b)
		d = newpromise();
	else{
		(dp, dres, drej) := newpromisecap(cv);
		d = dp;
	}
	attach(src, onf, onr, d);
	return d;
}

# ---------- jobs ----------

runjobs(g: ref G, rr: ref JsRead->R)
{
	while(jobs != nil){
		t := hd jobs;
		jobs = tl jobs;
		r: JsRead->V;
		if(t.cb.tag == JsRead->VUNDEF){
			if(t.bad)
				rejectp(t.p, t.v);
			else
				resolvep(t.p, t.v);
			continue;
		}
		r = callv(g, rr, t.cb, mkundef(), array[1] of {* => t.v});
		resolvep(t.p, r);
	}
}

# ---------- the DOM as a mounted tree ----------

domread(p: string): string
{
	fd := sys->open(p, Sys->OREAD);
	if(fd == nil)
		return "";
	buf := array[65536] of byte;
	n := sys->read(fd, buf, len buf);
	if(n <= 0)
		return "";
	return string buf[0:n];
}

domwrite(p: string, s: string)
{
	fd := sys->open(p, Sys->OWRITE);
	if(fd == nil)
		return;
	b := array of byte s;
	sys->write(fd, b, len b);
}

domsetattr(p: string, name: string, s: string)
{
	q := p + "/@" + name;
	fd := sys->open(q, Sys->OWRITE);
	if(fd == nil)
		fd = sys->create(q, Sys->OWRITE, 8r666);
	if(fd == nil)
		return;
	b := array of byte s;
	sys->write(fd, b, len b);
}

domattr(p: string, name: string): string
{
	return domread(p + "/@" + name);
}

domchildren(p: string): array of string
{
	fd := sys->open(p, Sys->OREAD);
	if(fd == nil)
		return array[0] of string;
	(ok, dirs) := sys->dirread(fd);
	out := array[0] of string;
	n := 0;
	if(ok > 0){
		out = array[ok] of string;
		for(i := 0; i < ok; i++){
			nm := dirs[i].name;
			if(nm == "" || nm[0] == '.' || nm[0] == '@' ||
			   nm == "text()" || nm == "style")
				continue;
			out[n++] = nm;
		}
	}
	return out[0:n];
}

domfindfrom(p: string, id: string): string
{
	if(domattr(p, "id") == id)
		return p;
	kids := domchildren(p);
	for(i := 0; i < len kids; i++){
		r := domfindfrom(p + "/" + kids[i], id);
		if(r != "")
			return r;
	}
	return "";
}

domfind(id: string): string
{
	return domfindfrom(domroot + "/body", id);
}

classhas(cls: string, c: string): int
{
	start := 0;
	for(i := 0; i <= len cls; i++){
		if(i == len cls || cls[i] == ' '){
			if(i > start && cls[start:i] == c)
				return 1;
			start = i + 1;
		}
	}
	return 0;
}

domsel(p: string, sel: string): string
{
	if(sel == "")
		return "";
	if(sel[0] == '#')
		return domfind(sel[1:]);
	if(sel[0] == '.'){
		kids := domchildren(p);
		for(i := 0; i < len kids; i++){
			q := p + "/" + kids[i];
			if(classhas(domattr(q, "class"), sel[1:]))
				return q;
			r := domsel(q, sel);
			if(r != "")
				return r;
		}
		return "";
	}
	kids := domchildren(p);
	for(j := 0; j < len kids; j++){
		q := p + "/" + kids[j];
		if(domread(q + "/.tag") == sel)
			return q;
		r := domsel(q, sel);
		if(r != "")
			return r;
	}
	return "";
}

mkelem(path: string): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_ELEM;
	o.path = path;
	return mkobj(o);
}

mklist(path: string): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_LIST;
	o.path = path;
	kids := domchildren(path);
	o.elems = array[len kids] of JsRead->V;
	for(i := 0; i < len kids; i++)
		o.elems[i] = mkelem(path + "/" + kids[i]);
	o.nelem = len kids;
	return mkobj(o);
}

mkclass(path: string): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_CLASS;
	o.path = path;
	return mkobj(o);
}

setplain(o: ref JsRead->Obj, name: string, val: JsRead->V)
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name){
			o.props[i].val = val;
			return;
		}
	np := array[o.nprop + 1] of JsRead->Prop;
	for(i = 0; i < o.nprop; i++)
		np[i] = o.props[i];
	np[o.nprop] = JsRead->Prop(name, val, 0);
	o.props = np;
	o.nprop++;
}

propflags(o: ref JsRead->Obj, name: string): int
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name)
			return o.props[i].flags;
	return 0;
}

P_NONENUM: con 1;
P_NONWRITE: con 2;
P_NONCONF: con 4;

pfget(o: ref JsRead->Obj, name: string): int
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name)
			return o.props[i].flags;
	return 0;
}

pfset(o: ref JsRead->Obj, name: string, bit: int, on: int)
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name){
			if(on)
				o.props[i].flags = o.props[i].flags | bit;
			else
				o.props[i].flags = o.props[i].flags & ~bit;
			return;
		}
}

ELEMKEY: con "@@elem:";
HOLEKEY: con "@@hole:";

elemkey(i: int): string
{
	return ELEMKEY + sys->sprint("%d", i);
}

holekey(i: int): string
{
	return HOLEKEY + sys->sprint("%d", i);
}

elemprop(name: string): int
{
	if(len name <= len ELEMKEY || name[0:len ELEMKEY] != ELEMKEY)
		return -1;
	return arrayname(name[len ELEMKEY:]);
}

grow_elems(o: ref JsRead->Obj, n: int)
{
	if(n <= len o.elems)
		return;
	nn := len o.elems * 2;
	if(nn < n)
		nn = n;
	ne := array[nn] of JsRead->V;
	for(i := 0; i < o.nelem; i++)
		ne[i] = o.elems[i];
	o.elems = ne;
}

ensure_len(o: ref JsRead->Obj, n: int)
{
	if(n <= o.nelem)
		return;
	grow_elems(o, n);
	for(i := o.nelem; i < n; i++)
		o.elems[i] = mkundef();
	o.nelem = n;
}

drop_elemprops(o: ref JsRead->Obj, from: int)
{
	n := 0;
	for(i := 0; i < o.nprop; i++){
		ei := elemprop(o.props[i].name);
		hi := -1;
		if(len o.props[i].name > len HOLEKEY &&
		   o.props[i].name[0:len HOLEKEY] == HOLEKEY)
			hi = arrayname(o.props[i].name[len HOLEKEY:]);
		if(ei >= from || hi >= from)
			continue;
		o.props[n] = o.props[i];
		n++;
	}
	o.nprop = n;
}

samezero(a: JsRead->V, b: JsRead->V): int
{
	if(a.tag == JsRead->VREAL && b.tag == JsRead->VINT)
		return a.r == real b.b;
	if(a.tag == JsRead->VINT && b.tag == JsRead->VREAL)
		return real a.b == b.r;
	if(a.tag == JsRead->VREAL && b.tag == JsRead->VREAL){
		if(isnanx(a.r) && isnanx(b.r))
			return 1;
		return a.r == b.r;
	}
	return sameval(a, b);
}

# strict equality (SameValueZero except that NaN never matches)
seqzero(a: JsRead->V, b: JsRead->V): int
{
	if((a.tag == JsRead->VREAL && isnanx(a.r)) ||
	   (b.tag == JsRead->VREAL && isnanx(b.r)))
		return 0;
	return samezero(a, b);
}

sameval(a: JsRead->V, b: JsRead->V): int
{
	if(a.tag != b.tag)
		return 0;
	if(a.tag == JsRead->VUNDEF || a.tag == JsRead->VNULL)
		return 1;
	if(a.tag == JsRead->VINT || a.tag == JsRead->VBOOL)
		return a.b == b.b;
	if(a.tag == JsRead->VREAL){
		if(isnanx(a.r) && isnanx(b.r))
			return 1;
		if(a.r == 0.0 && b.r == 0.0)
			return 1.0 / a.r == 1.0 / b.r;
		return a.r == b.r;
	}
	if(a.tag == JsRead->VSTR)
		return a.s == b.s;
	if(a.tag == JsRead->VOBJ)
		return a.o == b.o;
	if(a.tag == JsRead->VFUNC)
		return a.f == b.f;
	if(a.tag == VNATIVE)
		return a.b == b.b;
	if(a.tag == JsRead->VBIG){
		if((a.g != nil && a.g.w != 0) || (b.g != nil && b.g.w != 0)){
			ag := a.g;
			bg := b.g;
			if(ag == nil || ag.w == 0)
				ag = wbfrombig(a.bigv);
			if(bg == nil || bg.w == 0)
				bg = wbfrombig(b.bigv);
			return wbcmp(ag, bg) == 0;
		}
		return a.bigv == b.bigv;
	}
	return 0;
}

dhas(desc: ref JsRead->Obj, name: string): int
{
	q := desc;
	first := desc.nkind == OK_LIST;
	for(d := 0; d < 32 && q != nil; d++){
		if(hasplain(q, name))
			return 1;
		q = q.proto;
		if(q == nil && first){
			q = arrproto;
			first = 0;
		}
	}
	return 0;
}

dget(desc: ref JsRead->Obj, name: string): JsRead->V
{
	q := desc;
	first := desc.nkind == OK_LIST;
	for(d := 0; d < 32 && q != nil; d++){
		for(i := 0; i < q.nprop; i++)
			if(q.props[i].name == name){
				pv := q.props[i].val;
				if(pv.tag == JsRead->VOBJ &&
				   pv.o.nkind == OK_ACCESSOR){
					if(pv.o.gfn.tag == JsRead->VFUNC ||
					   pv.o.gfn.tag == VNATIVE)
						return callv(curg, currr,
							pv.o.gfn, mkobj(q), nil);
					return mkundef();
				}
				return pv;
			}
		q = q.proto;
		if(q == nil && first){
			q = arrproto;
			first = 0;
		}
	}
	return mkundef();
}

# ToPropertyKey for defineProperty's name argument
# a well-known symbol: an OK_SYMBOL whose property key is the internal @@name
wksym(key: string): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_SYMBOL;
	o.boxed = key;
	if(symproto != nil)
		o.proto = symproto;
	return mkobj(o);
}

propekey(v: JsRead->V): string
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		return v.o.boxed;
	if(v.tag == JsRead->VOBJ || v.tag == JsRead->VFUNC){
		p := toprim(curg, currr, v, "string");
		if(p.tag == JsRead->VOBJ || p.tag == JsRead->VFUNC)
			typethrow("Cannot convert object to property key");
		return strval(p);
	}
	return strval(v);
}

# module namespace [[DefineOwnProperty]]: only no-change redefinitions
defnsprop(o: ref JsRead->Obj, key: string, desc: ref JsRead->Obj): int
{
	found := -1;
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == key){
			found = i;
			break;
		}
	if(found < 0)
		return 0;
	if(dhas(desc, "get") || dhas(desc, "set"))
		return 0;
	fl := o.props[found].flags;
	curw := (fl & P_NONWRITE) == 0;
	cure := (fl & P_NONENUM) == 0;
	if(dhas(desc, "configurable") &&
	   truthy(dget(desc, "configurable")))
		return 0;
	if(dhas(desc, "enumerable") &&
	   truthy(dget(desc, "enumerable")) != cure)
		return 0;
	if(dhas(desc, "writable") &&
	   truthy(dget(desc, "writable")) != curw)
		return 0;
	if(dhas(desc, "value") &&
	   !sameval(getplain(o, key), dget(desc, "value")))
		return 0;
	return 1;
}

# define one property from a descriptor object; returns 1, throws TypeError
# on an incompatible redefinition
# CanonicalNumericIndexString: 1 = canonical valid integer form,
# -1 = canonical numeric but not an integer (or -0), 0 = not numeric
tacanon(key: string): int
{
	if(key == "-0")
		return -1;
	if(key == "NaN" || key == "Infinity" || key == "-Infinity")
		return -1;
	if(len key == 0)
		return 0;
	if(key[0] == '+')
		return 0;
	dot := -1;
	exp := 0;
	for(i := 0; i < len key; i++){
		c := key[i];
		if(c == '.'){
			dot = i;
			continue;
		}
		if(c == 'e' || c == 'E'){
			exp = 1;
			continue;
		}
		if(c >= '0' && c <= '9')
			continue;
		if(c == '-' && i == 0)
			continue;
		return 0;
	}
	if(dot >= 0){
		# String(number) never keeps a trailing fractional zero and
		# uses exponent form for magnitudes below 1e-6
		if(key[len key - 1] == '0')
			return 0;
		if(len key - dot - 1 > 0 && key[dot+1] == '0'){
			z := 0;
			for(i2 := dot + 1; i2 < len key && key[i2] == '0'; i2++)
				z++;
			if(z >= 6)
				return 0;
		}
	}
	if(exp == 0 && dot < 0 && len key > 1 && key[0] == '0')
		return 0;
	if(exp == 0 && dot < 0 && len key > 2 && key[0] == '-' &&
	   key[1] == '0')
		return 0;
	dig := 1;
	for(i3 := 0; i3 < len key; i3++)
		if(key[i3] < '0' || key[i3] > '9'){
			dig = 0;
			break;
		}
	if(dig != 0){
		if(len key > 21)
			return 0;
		return 1;
	}
	return -1;
}

defpropobj(o: ref JsRead->Obj, key: string, desc: ref JsRead->Obj): int
{
	hasval := dhas(desc, "value");
	hasget := dhas(desc, "get");
	hasset := dhas(desc, "set");
	hasw := dhas(desc, "writable");
	hase := dhas(desc, "enumerable");
	hasc := dhas(desc, "configurable");
	gv := dget(desc, "get");
	sv := dget(desc, "set");
	if(hasget && gv.tag != JsRead->VUNDEF && gv.tag != JsRead->VFUNC &&
	   gv.tag != VNATIVE)
		typethrow("Getter must be a function");
	if(hasset && sv.tag != JsRead->VUNDEF && sv.tag != JsRead->VFUNC &&
	   sv.tag != VNATIVE)
		typethrow("Setter must be a function");
	if((hasget || hasset) && (hasval || hasw))
		typethrow("Invalid property descriptor");
	if(o.nkind == OK_LIST && o.takind == 0 && key == "length"){
		lfl := pfget(o, "@@length") | P_NONENUM | P_NONCONF;
		if(hasget || hasset)
			typethrow("Invalid property descriptor");
		if((lfl & P_NONCONF) != 0){
			if(hasc && truthy(dget(desc, "configurable")))
				typethrow("Cannot redefine property");
			if(hase && truthy(dget(desc, "enumerable")))
				typethrow("Cannot redefine property");
			if(hasw && truthy(dget(desc, "writable")) &&
			   (lfl & P_NONWRITE) != 0)
				typethrow("Cannot redefine property");
		}
		if(hasval){
			x := numval(toprim(curg, currr, dget(desc, "value"),
				"number"));
			if(isnanx(x) || x < 0.0 || x > 4294967295.0)
				errthrow(E_RANGE, "Invalid array length");
			n := truncr(x);
			if(real n != x)
				errthrow(E_RANGE, "Invalid array length");
			if(n > 1000000)
				typethrow("array too large");
			if((lfl & P_NONWRITE) != 0 && n != o.nelem)
				typethrow("Cannot redefine property");
			if(n < o.nelem){
				for(k := n; k < o.nelem; k++){
					ek := elemkey(k);
					if(hasplain(o, ek) &&
					   (pfget(o, ek) & P_NONCONF) != 0)
						typethrow("Cannot redefine property");
				}
				o.nelem = n;
				drop_elemprops(o, n);
			}else
				ensure_len(o, n);
		}
		if(hasw){
			if(truthy(dget(desc, "writable")))
				lfl = lfl & ~P_NONWRITE;
			else
				lfl = lfl | P_NONWRITE;
		}
		lfl = lfl | P_NONENUM | P_NONCONF;
		setplain(o, "@@length", mkint(o.nelem));
		pfset(o, "@@length", 7, 0);
		for(i := 0; i < o.nprop; i++)
			if(o.props[i].name == "@@length"){
				o.props[i].flags = lfl;
				break;
			}
		return 1;
	}
	if(o.nkind == OK_LIST){
		ai := arrayname(key);
		if(o.takind != 0 && tacanon(key) != 0){
			# integer-indexed exotic object: invalid indices return false
			if(tacanon(key) < 0 || ai < 0)
				return 0;
			if(o.pval.tag == JsRead->VOBJ &&
			   o.pval.o.nkind == OK_ABUF &&
			   o.pval.o.tstr == "detached")
				return 0;
			if(ai >= o.nelem)
				return 0;
			if(hasc && !truthy(dget(desc, "configurable")))
				return 0;
			if(hase && !truthy(dget(desc, "enumerable")))
				return 0;
			if(hasget || hasset)
				return 0;
			if(hasw && !truthy(dget(desc, "writable")))
				return 0;
			if(hasval){
				dv9 := tacoerce(o.takind,
					dget(desc, "value"));
				o.elems[ai] = dv9;
				bb := tahasbuf(o);
				if(bb != nil)
					taenc1(bb, o.off +
						ai * tabytes(o.takind),
						o.takind, dv9);
			}
			return 1;
		}
		if(ai >= 0 && o.takind != 0)
			return 0;
		if(ai >= 0){
			ek := elemkey(ai);
			hasd := hasplain(o, ek);
			impl := ai < o.nelem;
			oldflags := P_NONENUM | P_NONWRITE | P_NONCONF;
			oldval := mkundef();
			oldacc := 0;
			flags: int;
			v: JsRead->V;
			ao: ref JsRead->Obj;
			if(hasd){
				oldval = getplain(o, ek);
				oldflags = pfget(o, ek);
				oldacc = oldval.tag == JsRead->VOBJ &&
					oldval.o.nkind == OK_ACCESSOR;
			}else if(impl){
				oldflags = 0;
				oldval = o.elems[ai];
			}else{
				if(o.frozen != 0){
					if(o.takind != 0)
						return 0;
					typethrow("Cannot define property");
				}
				if(o.takind == 0 &&
				   (pfget(o, "@@length") & P_NONWRITE) != 0)
					typethrow("Cannot define property");
			}
			if((hasd || impl) && (oldflags & P_NONCONF) != 0){
				if(oldacc != (hasget || hasset))
					typethrow("Cannot redefine property");
				if(oldacc && hasget &&
				   !sameval(oldval.o.gfn, gv))
					typethrow("Cannot redefine property");
				if(oldacc && hasset &&
				   !sameval(oldval.o.sfn, sv))
					typethrow("Cannot redefine property");
				if(hasc && truthy(dget(desc, "configurable")))
					typethrow("Cannot redefine property");
				if(hase && truthy(dget(desc, "enumerable")) !=
				   ((oldflags & P_NONENUM) == 0))
					typethrow("Cannot redefine property");
				if(!oldacc && hasw &&
				   (oldflags & P_NONWRITE) != 0 &&
				   truthy(dget(desc, "writable")))
					typethrow("Cannot redefine property");
				if(!oldacc && (oldflags & P_NONWRITE) != 0 &&
				   hasval && !sameval(oldval, dget(desc, "value")))
					typethrow("Cannot redefine property");
			}
			flags = oldflags;
			v = oldval;
			if(hasget || hasset){
				if(oldacc)
					ao = oldval.o;
				else{
					ao = ref JsRead->Obj;
					ao.nkind = OK_ACCESSOR;
				}
				if(hasget)
					ao.gfn = gv;
				if(hasset)
					ao.sfn = sv;
				v = mkobj(ao);
				flags = flags & ~P_NONWRITE;
			}else{
				if(hasval)
					v = dget(desc, "value");
				else if(oldacc && !hasw)
					v = oldval;
				else if(oldacc)
					v = mkundef();
			}
			if(oldacc && (hasval || hasw))
				flags = flags | P_NONWRITE;
			if(hasw && !hasget && !hasset){
				if(truthy(dget(desc, "writable")))
					flags = flags & ~P_NONWRITE;
				else
					flags = flags | P_NONWRITE;
			}
			if(hase){
				if(truthy(dget(desc, "enumerable")))
					flags = flags & ~P_NONENUM;
				else
					flags = flags | P_NONENUM;
			}
			if(hasc){
				if(truthy(dget(desc, "configurable")))
					flags = flags & ~P_NONCONF;
				else
					flags = flags | P_NONCONF;
			}
			isacc := hasget || hasset ||
				(oldacc && !hasval && !hasw);
			if(o.takind != 0 && !isacc)
				v = tacoerce(o.takind, v);
			ensure_len(o, ai + 1);
			if(isacc)
				o.elems[ai] = mkundef();
			else
				o.elems[ai] = v;
			delprop(mkobj(o), mkstr(holekey(ai)));
			setplain(o, ek, v);
			pfset(o, ek, 7, 0);
			for(i := 0; i < o.nprop; i++)
				if(o.props[i].name == ek){
					o.props[i].flags = flags;
					break;
				}
			return 1;
		}
	}
	if(o.nkind == OK_BOX && o.pval.tag == JsRead->VSTR){
		bi := arrayname(key);
		if(key == "length" || (bi >= 0 && bi < len o.pval.s))
			typethrow("Cannot redefine property");
		exists := hasplain(o, key);
		if(!exists && o.frozen != 0)
			typethrow("Cannot define property");
		setplain(o, key, dget(desc, "value"));
		return 1;
	}
	exists := hasplain(o, key);
	if(!exists && o.frozen != 0){
		if(o.takind != 0)
			return 0;
		typethrow("Cannot define property");
	}
	oldflags := pfget(o, key);
	if(!exists)
		oldflags = P_NONENUM | P_NONWRITE | P_NONCONF;
	oldval := getplain(o, key);
	oldacc := oldval.tag == JsRead->VOBJ && oldval.o.nkind == OK_ACCESSOR;
	if(exists && (oldflags & P_NONCONF) != 0){
		if(oldacc != (hasget || hasset))
			typethrow("Cannot redefine property");
		if(oldacc && hasget &&
		   !sameval(oldval.o.gfn, gv))
			typethrow("Cannot redefine property");
		if(oldacc && hasset &&
		   !sameval(oldval.o.sfn, sv))
			typethrow("Cannot redefine property");
		if(hasc && truthy(dget(desc, "configurable")))
			typethrow("Cannot redefine property");
		if(hase && truthy(dget(desc, "enumerable")) !=
		   ((oldflags & P_NONENUM) == 0))
			typethrow("Cannot redefine property");
		if(!oldacc && hasw){
			nw := truthy(dget(desc, "writable"));
			if((oldflags & P_NONWRITE) != 0 && nw)
				typethrow("Cannot redefine property");
			if((oldflags & P_NONWRITE) != 0 && hasval &&
			   !sameval(oldval, dget(desc, "value")))
				typethrow("Cannot redefine property");
		}
		if(!oldacc && !hasw && hasval && (oldflags & P_NONWRITE) != 0 &&
		   !sameval(oldval, dget(desc, "value")))
			typethrow("Cannot redefine property");
	}
	flags := oldflags;
	if(!exists)
		flags = P_NONENUM | P_NONWRITE | P_NONCONF;
	if(hasget || hasset){
		ao: ref JsRead->Obj;
		if(oldacc)
			ao = oldval.o;
		else{
			ao = ref JsRead->Obj;
			ao.nkind = OK_ACCESSOR;
		}
		if(hasget)
			ao.gfn = gv;
		if(hasset)
			ao.sfn = sv;
		setplain(o, key, mkobj(ao));
		flags = flags & ~P_NONWRITE;
	}else{
		v: JsRead->V;
		if(hasval)
			v = dget(desc, "value");
		else if(oldacc && !hasw)
			v = oldval;
		else if(oldacc)
			v = mkundef();
		else
			v = oldval;
		setplain(o, key, v);
		if(oldacc && (hasval || hasw))
			flags = flags | P_NONWRITE;
		if(hasw){
			if(truthy(dget(desc, "writable")))
				flags = flags & ~P_NONWRITE;
			else
				flags = flags | P_NONWRITE;
		}
	}
	if(hase){
		if(truthy(dget(desc, "enumerable")))
			flags = flags & ~P_NONENUM;
		else
			flags = flags | P_NONENUM;
	}
	if(hasc){
		if(truthy(dget(desc, "configurable")))
			flags = flags & ~P_NONCONF;
		else
			flags = flags | P_NONCONF;
	}
	pfset(o, key, 7, 0);
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == key){
			o.props[i].flags = flags;
			break;
		}
	return 1;
}

defpropfun(f: ref JsRead->Func, key: string, desc: ref JsRead->Obj): int
{
	hasval := dhas(desc, "value");
	hasget := dhas(desc, "get");
	hasset := dhas(desc, "set");
	hasw := dhas(desc, "writable");
	hase := dhas(desc, "enumerable");
	hasc := dhas(desc, "configurable");
	gv := dget(desc, "get");
	sv := dget(desc, "set");
	if(hasget && gv.tag != JsRead->VUNDEF && gv.tag != JsRead->VFUNC &&
	   gv.tag != VNATIVE)
		typethrow("Getter must be a function");
	if(hasset && sv.tag != JsRead->VUNDEF && sv.tag != JsRead->VFUNC &&
	   sv.tag != VNATIVE)
		typethrow("Setter must be a function");
	if((hasget || hasset) && (hasval || hasw))
		typethrow("Invalid property descriptor");
	exists := hasfprop(f, key) || key == "name" ||
		key == "length" || key == "prototype";
	oldfl := 0;
	oldval := getfprop(f, key);
	if(hasfprop(f, key))
		oldfl = fpfget(f, key);
	if(key == "prototype")
		oldfl = P_NONENUM | P_NONCONF;
	else if(key == "name" || key == "length")
		oldfl = P_NONENUM | P_NONWRITE;
	oldacc := oldval.tag == JsRead->VOBJ &&
		oldval.o.nkind == OK_ACCESSOR;
	if(exists && (oldfl & P_NONCONF) != 0){
		if(oldacc != (hasget || hasset))
			typethrow("Cannot redefine property");
		if(hasc && truthy(dget(desc, "configurable")))
			typethrow("Cannot redefine property");
		if(hase && truthy(dget(desc, "enumerable")) !=
		   ((oldfl & P_NONENUM) == 0))
			typethrow("Cannot redefine property");
		if(oldacc){
			if(hasget && !sameval(oldval.o.gfn, gv))
				typethrow("Cannot redefine property");
			if(hasset && !sameval(oldval.o.sfn, sv))
				typethrow("Cannot redefine property");
		}else{
			if(hasw && truthy(dget(desc, "writable")) &&
			   (oldfl & P_NONWRITE) != 0)
				typethrow("Cannot redefine property");
			if(hasval && (oldfl & P_NONWRITE) != 0 &&
			   !sameval(oldval, dget(desc, "value")))
				typethrow("Cannot redefine property");
		}
	}
	flags := oldfl;
	if(hasget || hasset){
		ao: ref JsRead->Obj;
		if(oldacc)
			ao = oldval.o;
		else{
			ao = ref JsRead->Obj;
			ao.nkind = OK_ACCESSOR;
		}
		if(hasget)
			ao.gfn = gv;
		if(hasset)
			ao.sfn = sv;
		setfprop(f, key, mkobj(ao));
		flags = flags & ~P_NONWRITE;
	}else{
		v: JsRead->V;
		if(hasval)
			v = dget(desc, "value");
		else if(oldacc)
			v = mkundef();
		else
			v = oldval;
		setfprop(f, key, v);
		if(oldacc && (hasval || hasw))
			flags = flags | P_NONWRITE;
		if(hasw){
			if(truthy(dget(desc, "writable")))
				flags = flags & ~P_NONWRITE;
			else
				flags = flags | P_NONWRITE;
		}
	}
	if(hase){
		if(truthy(dget(desc, "enumerable")))
			flags = flags & ~P_NONENUM;
		else
			flags = flags | P_NONENUM;
	}
	if(hasc){
		if(truthy(dget(desc, "configurable")))
			flags = flags & ~P_NONCONF;
		else
			flags = flags | P_NONCONF;
	}
	if(!hasfprop(f, key))
		setfprop(f, key, getfprop(f, key));
	for(i := 0; i < f.nprop; i++)
		if(f.props[i].name == key){
			f.props[i].flags = flags;
			break;
		}
	return 1;
}

descof(v: JsRead->V): ref JsRead->Obj
{
	if(v.tag == JsRead->VOBJ)
		return v.o;
	if(v.tag != JsRead->VFUNC && v.tag != VNATIVE)
		typethrow("Property description must be an object");
	o := ref JsRead->Obj;
	o.nkind = OK_PLAIN;
	if(v.tag == JsRead->VFUNC){
		if(funcproto != nil)
			o.proto = funcproto;
	}else
		o.proto = objproto;
	names := array[6] of {"value", "get", "set", "writable",
		"enumerable", "configurable"};
	for(i := 0; i < 6; i++)
		if(v.tag == JsRead->VFUNC){
			if(hasfprop(v.f, names[i]))
				setplain(o, names[i], getfprop(v.f, names[i]));
		}else if(nativeprops != nil && v.b >= 0 &&
			v.b < len nativeprops && nativeprops[v.b] != nil){
			if(hasplain(nativeprops[v.b], names[i]))
				setplain(o, names[i],
					getplain(nativeprops[v.b], names[i]));
		}
	return o;
}

defpropsall(tgt: JsRead->V, pv: JsRead->V): int
{
	if(pv.tag != JsRead->VOBJ)
		typethrow("Properties must be an object");
	for(i := 0; i < pv.o.nprop; i++){
		nm := pv.o.props[i].name;
		if((pv.o.props[i].flags & P_NONENUM) != 0)
			continue;
		if(len nm >= 2 && nm[0:2] == "@@")
			continue;
		dv := pv.o.props[i].val;
		if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_ACCESSOR){
			gv := dv.o.gfn;
			if(gv.tag == JsRead->VFUNC || gv.tag == VNATIVE)
				dv = callv(curg, currr, gv, pv, nil);
		}
		kv := descof(dv);
		rc := 1;
		if(tgt.tag == JsRead->VOBJ)
			rc = defpropobj(tgt.o, nm, kv);
		else if(tgt.tag == JsRead->VFUNC)
			rc = defpropfun(tgt.f, nm, kv);
		else
			rc = defpropobj(getnatprop(tgt.b), nm, kv);
		if(rc == 0)
			return 0;
	}
	return 1;
}

hideall(o: ref JsRead->Obj)
{
	if(o == nil)
		return;
	for(i := 0; i < o.nprop; i++)
		o.props[i].flags = o.props[i].flags | P_NONENUM;
}

markhiddenf(o: ref JsRead->Func, name: string)
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name){
			o.props[i].flags = o.props[i].flags | 1;
			return;
		}
}

markhidden(o: ref JsRead->Obj, name: string)
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name){
			o.props[i].flags = o.props[i].flags | 1;
			return;
		}
}

errname(cls: int): string
{
	if(cls == E_TYPE)
		return "TypeError";
	if(cls == E_RANGE)
		return "RangeError";
	if(cls == E_REF)
		return "ReferenceError";
	if(cls == E_SYNTAX)
		return "SyntaxError";
	if(cls == E_EVAL)
		return "EvalError";
	if(cls == E_URI)
		return "URIError";
	if(cls == E_TEST)
		return "Test262Error";
	return "Error";
}

errctor(cls: int): int
{
	if(cls == E_TYPE)
		return N_TYPEERROR;
	if(cls == E_RANGE)
		return N_RANGEERROR;
	if(cls == E_REF)
		return N_REFERROR;
	if(cls == E_SYNTAX)
		return N_SYNTAXERROR;
	if(cls == E_EVAL)
		return N_EVALERROR;
	if(cls == E_URI)
		return N_URIERROR;
	if(cls == E_TEST)
		return N_ERROR_CTOR;
	return N_ERROR;
}

mkerr(cls: int, msg: string): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_PLAIN;
	o.etype = cls;
	if(errprotos != nil && cls >= 0 && cls < len errprotos &&
	   errprotos[cls] != nil)
		o.proto = errprotos[cls];
	else if(errorproto != nil)
		o.proto = errorproto;
	setplain(o, "@@err", mkbool(1));
	setplain(o, "name", mkstr(errname(cls)));
	setplain(o, "message", mkstr(msg));
	return mkobj(o);
}

nativeName(id: int): string
{
	if(id == N_ERROR)
		return "Error";
	if(id == N_TYPEERROR)
		return "TypeError";
	if(id == N_RANGEERROR)
		return "RangeError";
	if(id == N_REFERROR)
		return "ReferenceError";
	if(id == N_SYNTAXERROR)
		return "SyntaxError";
	if(id == N_EVALERROR)
		return "EvalError";
	if(id == N_URIERROR)
		return "URIError";
	if(id == N_OBJECT_CTOR)
		return "Object";
	if(id == N_ARRAY_CTOR)
		return "Array";
	if(id == N_ERROR_CTOR)
		return "Test262Error";
	return "";
}

getplain(o: ref JsRead->Obj, name: string): JsRead->V
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name){
			v := o.props[i].val;
			if(v.tag == JsRead->VOBJ && v.o != nil &&
			   v.o.isbind != 0 && v.o.cell != nil)
				return v.o.cell.pval;
			return v;
		}
	return mkundef();
}

datefmt(o: ref JsRead->Obj): string
{
	if(o.dval != o.dval)
		return "Invalid Date";
	(y, mo, d, h, mi, sec, msec, wd) := dateparts(o.dval);
	days := array[7] of {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
	months := array[12] of {"Jan", "Feb", "Mar", "Apr", "May", "Jun",
		"Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
	return sys->sprint("%s %s %02d %04d %02d:%02d:%02d GMT",
		days[wd], months[mo - 1], d, y, h, mi, sec);
}

getprop(v: JsRead->V, name: string): JsRead->V
{
	lastfield = name;
	if(v.tag == JsRead->VOBJ && v.o.isns != 0){
		for(di := 0; di < modn; di++)
			if(moddefer[di] != 0 &&
			   modns[di].tag == JsRead->VOBJ &&
			   modns[di].o == v.o){
				moddefer[di] = 0;
				evalmodule(di);
				break;
			}
	}
	if(name == "__proto__" && v.tag == JsRead->VOBJ &&
	   !hasplain(v.o, "__proto__")){
		if(v.o.nullproto != 0)
			return mkundef();
		if(v.o.proto != nil)
			return mkobj(v.o.proto);
		return mkobj(objproto);
	}
	if(v.tag == JsRead->VUNDEF)
		typethrow("undefined has no properties");
	if(v.tag == JsRead->VNULL)
		typethrow("null has no properties");
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_GLOBAL)
		return getg(curg, name);
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_PROXY){
		tr := proxytrap(v, "get");
		if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
			three := array[3] of JsRead->V;
			three[0] = v.o.pval;
			three[1] = mkstr(name);
			three[2] = v;
			rv := callv(curg, currr, tr, v.o.gfn, three);
			tv := v.o.pval;
			if(inv_own(tv, name) &&
			   (inv_flags(tv, name) & P_NONCONF) != 0){
				raw := inv_get(tv, name);
				if(raw.tag == JsRead->VOBJ &&
				   raw.o.nkind == OK_ACCESSOR){
					if(raw.o.gfn.tag != JsRead->VFUNC &&
					   raw.o.gfn.tag != VNATIVE)
						typethrow("proxy get invariant");
				}else if((inv_flags(tv,name) &
					P_NONWRITE) != 0 &&
					!sameval(rv, raw))
					typethrow("proxy get invariant");
			}
			return rv;
		}
		if(v.o.pval.tag == JsRead->VOBJ &&
		   v.o.pval.o.nkind == OK_PROXY){
			tr2 := proxytrap(v.o.pval, "get");
			if(tr2.tag == JsRead->VFUNC ||
			   tr2.tag == VNATIVE){
				three2 := array[3] of JsRead->V;
				three2[0] = v.o.pval.o.pval;
				three2[1] = mkstr(name);
				three2[2] = v;
				return callv(curg, currr, tr2,
					v.o.pval.o.gfn, three2);
			}
		}
		return getprop(v.o.pval, name);
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_STRPROTO){
		if(hasplain(v.o, name)){
			pv := getplain(v.o, name);
			if(pv.tag == JsRead->VOBJ &&
			   pv.o.nkind == OK_ACCESSOR){
				if(pv.o.gfn.tag == JsRead->VFUNC ||
				   pv.o.gfn.tag == VNATIVE)
					return callv(curg, currr,
						pv.o.gfn, v, nil);
				return mkundef();
			}
			return pv;
		}
		tmp: JsRead->V;
		tmp.tag = JsRead->VSTR;
		return getprop(tmp, name);
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_BOX){
		pv0 := getplain(v.o, name);
		if(pv0.tag != JsRead->VUNDEF)
			return pv0;
		if(v.o.pval.tag == JsRead->VSTR){
			bi := arrayname(name);
			if(bi >= 0 && bi < len v.o.pval.s)
				return mkstr(v.o.pval.s[bi:bi+1]);
		}
		return getprop(v.o.pval, name);
	}
	if(v.tag == JsRead->VFUNC){
		pv := getfprop(v.f, name);
		if(pv.tag == JsRead->VOBJ && pv.o.nkind == OK_ACCESSOR){
			gv := pv.o.gfn;
			if(gv.tag == JsRead->VFUNC || gv.tag == VNATIVE)
				return callv(curg, currr, gv, v, nil);
			return mkundef();
		}
		if(pv.tag != JsRead->VUNDEF)
			return pv;
		# Function.prototype may be patched by the program
		if(funcproto != nil){
			pp0 := getplain(funcproto, name);
			if(pp0.tag == JsRead->VOBJ &&
			   pp0.o.nkind == OK_ACCESSOR){
				gv0 := pp0.o.gfn;
				if(gv0.tag == JsRead->VFUNC ||
				   gv0.tag == VNATIVE)
					return callv(curg, currr, gv0, v, nil);
			}
			if(pp0.tag != JsRead->VUNDEF)
				return pp0;
		}
		if(name == "toString")
			return nat(name, N_TOSTRING);
		if(name == "valueOf")
			return nat(name, N_VALUEOF);
		if(name == "call")
			return nat(name, N_FUNC_CALL);
		if(name == "apply")
			return nat(name, N_FUNC_APPLY);
		if(name == "bind")
			return nat(name, N_FUNC_BIND);
		if(name == "hasOwnProperty")
			return nat(name, N_HASOWN);
		if(name == "propertyIsEnumerable")
			return nat(name, N_PROPENUM);
		if(name == "prototype"){
			po := ref JsRead->Obj;
			po.nkind = OK_PLAIN;
			setplain(po, "constructor", v);
			pv = mkobj(po);
			setfprop(v.f, "prototype", pv);
			return pv;
		}
		if(name == "constructor")
			return getg(curg, "Function");
		if(name == "caller" || name == "arguments"){
			if((v.f.jsmode & 1) != 0)
				typethrow("caller and arguments are not accessible");
			return mknull();
		}
		if(funcproto != nil){
			pp := getplain(funcproto, name);
			if(pp.tag == JsRead->VOBJ && pp.o.nkind == OK_ACCESSOR){
				gv := pp.o.gfn;
				if(gv.tag == JsRead->VFUNC || gv.tag == VNATIVE)
					return callv(curg, currr, gv, v, nil);
			}
			if(pp.tag != JsRead->VUNDEF)
				return pp;
		}
		sv := getfprop(v.f, "@@super");
		if(sv.tag == JsRead->VOBJ || sv.tag == JsRead->VFUNC ||
		   sv.tag == VNATIVE){
			raw: JsRead->V;
			raw = mkundef();
			if(sv.tag == VNATIVE && nativeprops != nil &&
			   sv.b >= 0 && sv.b < len nativeprops &&
			   nativeprops[sv.b] != nil)
				raw = getplain(nativeprops[sv.b], name);
			else if(sv.tag == JsRead->VFUNC)
				raw = getfprop(sv.f, name);
			else if(sv.tag == JsRead->VOBJ)
				raw = getplain(sv.o, name);
			if(raw.tag == JsRead->VOBJ &&
			   raw.o.nkind == OK_ACCESSOR &&
			   (raw.o.gfn.tag == JsRead->VFUNC ||
			    raw.o.gfn.tag == VNATIVE))
				return callv(curg, currr, raw.o.gfn, v, nil);
			rv := getprop(sv, name);
			if(rv.tag != JsRead->VUNDEF)
				return rv;
		}
		return pv;
	}
	if(v.tag == VNATIVE){
		if(isnatgone(v.b, name))
			return mkundef();
		if((name == "name" || name == "length" ||
		    name == "prototype") && isnatdel(v.b, name))
			return mkundef();
		if(name == "name"){
			if(v.s != "")
				return mkstr(v.s);
			if(v.b >= 0 && v.b < len natname && natname[v.b] != "")
				return mkstr(natname[v.b]);
			return mkstr(nativeName(v.b));
		}
		if(name == "length"){
			if(v.b >= 0 && v.b < len natlen && natlen[v.b] >= 0)
				return mkint(natlen[v.b]);
			if(v.s != "")
				return mkint(arityof(v.s));
			if(v.b >= N_TA_INT8 && v.b <= N_TA_BIGUINT64)
				return mkint(3);
			if(v.b == N_MAP_CTOR || v.b == N_SET_CTOR ||
			   v.b == N_WEAKMAP_CTOR || v.b == N_WEAKSET_CTOR ||
			   v.b == N_SYMBOL || v.b == N_ITER_CTOR)
				return mkint(0);
			if(v.b >= 0 && v.b < len natlen && natlen[v.b] >= 0)
				return mkint(natlen[v.b]);
			return mkint(1);
		}
		if(name == "call")
			return nat(name, N_FUNC_CALL);
		if(name == "apply")
			return nat(name, N_FUNC_APPLY);
		if(name == "bind")
			return nat(name, N_FUNC_BIND);
		if(name == "hasOwnProperty")
			return nat(name, N_HASOWN);
		if(name == "propertyIsEnumerable")
			return nat(name, N_PROPENUM);
		if(name == "prototype"){
			if(v.b == N_ARRAY_CTOR)
				return mkobj(arrproto);
			if(v.b == N_OBJECT_CTOR)
				return mkobj(objproto);
			if(v.b == N_FUNCTION)
				return mkobj(funcproto);
			if(v.b == N_BOOLEAN)
				return mkobj(boolproto);
			if(v.b == N_NUMBER)
				return mkobj(numproto);
			if(v.b == N_STRING)
				return mkobj(strproto);
			if(v.b == N_DATE_CTOR)
				return mkobj(dateproto);
		}
		if(v.b >= 0 && v.b < len nativeprops &&
		   nativeprops[v.b] != nil){
			pv := getplain(nativeprops[v.b], name);
			if(pv.tag == JsRead->VOBJ && pv.o.nkind == OK_ACCESSOR){
				gv := pv.o.gfn;
				if(gv.tag == JsRead->VFUNC || gv.tag == VNATIVE)
					return callv(curg, currr, gv, v, nil);
				return mkundef();
			}
			if(pv.tag != JsRead->VUNDEF)
				return pv;
		}
		if(v.b == N_OBJECT_CTOR && name == "keys")
			return nat(name, N_OBJ_KEYITER);
		if(v.b == N_OBJECT_CTOR && name == "defineProperty")
			return nat(name, N_OBJ_DEFPROP);
		if(v.b == N_ARRAY_CTOR && name == "isArray")
			return nat(name, N_ARR_ISARRAY);
		if(v.b == N_REGEX_CTOR && name == "escape")
			return nat(name, N_REGEX_ESCAPE);
		if(v.b >= N_TA_INT8 && v.b <= N_TA_BIGUINT64){
			k := TA_INT8 + (v.b - N_TA_INT8);
			if(name == "BYTES_PER_ELEMENT")
				return mkint(tabytes(k));
			if(name == "prototype")
				return tapcproto(v.b);
			if(name == "from")
				return nat(name, N_TA_FROM);
			if(name == "of")
				return nat(name, N_TA_OF);
			if(name == "@@species")
				return v;
		}
		if(v.b == N_TYPEDARRAY_CTOR){
			if(name == "prototype")
				return tapcproto(v.b);
			if(name == "from")
				return nat(name, N_TA_FROM);
			if(name == "of")
				return nat(name, N_TA_OF);
			if(name == "@@species")
				return v;
		}
		if(name == "prototype"){
			ci := intlcidx(v.b);
			if(ci >= 0)
				return mkobj(intlpro[ci]);
		}
		if(v.b == N_SAB_CTOR && name == "prototype")
			return mkobj(sabproto);
		if(v.b == N_ABUF_CTOR && name == "prototype")
			return mkobj(abufproto);
		if(v.b == N_DVIEW_CTOR && name == "prototype")
			return mkobj(dvproto);
		if(name == "@@species" &&
		   (v.b == N_ARRAY_CTOR || v.b == N_MAP_CTOR ||
		    v.b == N_SET_CTOR || v.b == N_REGEX_CTOR ||
		    v.b == N_PROMISE_CTOR || v.b == N_ABUF_CTOR ||
		    v.b == N_SAB_CTOR || v.b == N_DVIEW_CTOR ||
		    v.b == N_TYPEDARRAY_CTOR))
			return v;
		if(v.b == N_ARRAY_CTOR && name == "fromAsync")
			return nat(name, N_ARR_FROMASYNC);
		if(v.b == N_ARRAY_CTOR && name == "from")
			return nat(name, N_ARR_FROM);
		if(v.b == N_ARRAY_CTOR && name == "of")
			return nat(name, N_ARR_OF);
		if(v.b == N_TD_PDATE_CTOR){
			if(name == "prototype") return mkobj(tdpro[TD_PDATE]);
			if(name == "from") return nat(name, N_TD_PDATE_FROM);
			if(name == "compare") return nat(name, N_TD_COMPARE);
		}
		if(v.b == N_TD_PTIME_CTOR){
			if(name == "prototype") return mkobj(tdpro[TD_PTIME]);
			if(name == "from") return nat(name, N_TD_PTIME_FROM);
			if(name == "compare") return nat(name, N_TD_COMPARE);
		}
		if(v.b == N_TD_ZDT_CTOR){
			if(name == "prototype") return mkobj(tdpro[TD_ZDT]);
			if(name == "from") return nat(name, N_TD_ZDT_FROM);
			if(name == "compare") return nat(name, N_TD_COMPARE);
		}
		if(v.b == N_TD_PYM_CTOR){
			if(name == "prototype") return mkobj(tdpro[TD_PYM]);
			if(name == "from") return nat(name, N_TD_PYM_FROM);
			if(name == "compare") return nat(name, N_TD_COMPARE);
		}
		if(v.b == N_TD_PMD_CTOR){
			if(name == "prototype") return mkobj(tdpro[TD_PMD]);
			if(name == "from") return nat(name, N_TD_PMD_FROM);
		}
		if(v.b == N_TD_PDT_CTOR){
			if(name == "prototype") return mkobj(tdpro[TD_DATETIME]);
			if(name == "from") return nat(name, N_TD_PDT_FROM);
			if(name == "compare") return nat(name, N_TD_COMPARE);
		}
		if(v.b == N_TD_DURATION_CTOR){
			if(name == "prototype") return mkobj(tdpro[TD_DURATION]);
			if(name == "from") return nat(name, N_TD_DURATION_FROM);
			if(name == "compare") return nat(name, N_TD_COMPARE);
		}
		if(v.b == N_TD_INSTANT_CTOR){
			if(name == "prototype") return mkobj(tdpro[TD_INSTANT]);
			if(name == "from") return nat(name, N_TD_INSTANT_FROM);
			if(name == "fromEpochMilliseconds")
				return nat(name, N_TD_INST_FROMMS);
			if(name == "fromEpochNanoseconds")
				return nat(name, N_TD_INST_FROMNS);
			if(name == "compare") return nat(name, N_TD_COMPARE);
		}
		if(v.b == N_DTF_CTOR){
			if(name == "prototype") return mkobj(intlpro[0]);
			if(name == "supportedLocalesOf") return mknative(N_DTF_SUPPORTED);
		}
		if(v.b == N_NF_CTOR){
			if(name == "prototype") return mkobj(intlpro[1]);
			if(name == "supportedLocalesOf") return mknative(N_NF_SUPPORTED);
		}
		if(v.b == N_COLL_CTOR){
			if(name == "prototype") return mkobj(intlpro[2]);
			if(name == "supportedLocalesOf") return mknative(N_COLL_SUPPORTED);
		}
		if(v.b == N_PLURAL_CTOR){
			if(name == "prototype") return mkobj(intlpro[3]);
			if(name == "supportedLocalesOf") return mknative(N_PLURAL_SUPPORTED);
		}
		if(v.b == N_LIST_CTOR){
			if(name == "prototype") return mkobj(intlpro[4]);
			if(name == "supportedLocalesOf") return mknative(N_LIST_SUPPORTED);
		}
		if(v.b == N_RTF_CTOR){
			if(name == "prototype") return mkobj(intlpro[5]);
			if(name == "supportedLocalesOf") return mknative(N_RTF_SUPPORTED);
		}
		if(v.b == N_SEG_CTOR){
			if(name == "prototype") return mkobj(intlpro[6]);
			if(name == "supportedLocalesOf") return mknative(N_SEG_SUPPORTED);
		}
		if(v.b == N_DISP_CTOR){
			if(name == "prototype") return mkobj(intlpro[7]);
			if(name == "supportedLocalesOf") return mknative(N_DISP_SUPPORTED);
		}
		if(v.b == N_DUR_CTOR){
			if(name == "prototype") return mkobj(intlpro[8]);
			if(name == "supportedLocalesOf") return mknative(N_DUR_SUPPORTED);
		}
		if(v.b == N_ITER_CTOR && name == "concat")
			return nat(name, N_ITER_CONCAT);
		if(v.b == N_ITER_CTOR && name == "zip")
			return nat(name, N_ITER_ZIP);
		if(v.b == N_ITER_CTOR && name == "zipKeyed")
			return nat(name, N_ITER_ZIPKEYED);
		if(v.b == N_ITER_CTOR && name == "from")
			return nat(name, N_ITER_FROM);
		if(v.b == N_ITER_CTOR && name == "concat")
			return nat(name, N_ITER_CONCAT);
		if(v.b == N_PROXY_CTOR && name == "prototype")
			return mkundef();
		if(v.b == N_ITER_CTOR && name == "prototype")
			return mkobj(iterproto);
		if(v.b == N_SYMBOL && name == "prototype")
			return mkobj(symproto);
		if(v.b == N_SYMBOL && name == "for")
			return nat(name, N_SYM_FOR);
		if(v.b == N_SYMBOL && name == "keyFor")
			return nat(name, N_SYM_KEYFOR);
		if(v.b == N_SYMBOL && name == "dispose")
			return symdispose;
		if(v.b == N_SYMBOL && name == "asyncDispose")
			return symadispose;
		if(v.b == N_STRING && name == "raw")
			return nat(name, N_STR_RAW);
		if(v.b == N_STRING && name == "fromCodePoint")
			return nat(name, N_STR_FROMCODEPOINT);
		if(v.b == N_PROMISE_CTOR){
			if(name == "resolve")
				return nat(name, N_PROMISE_RESOLVE_S);
			if(name == "reject")
				return nat(name, N_PROMISE_REJECT_S);
			if(name == "all")
				return nat(name, N_PROMISE_ALL);
			if(name == "race")
				return nat(name, N_PROMISE_RACE);
			if(name == "allSettled")
				return nat(name, N_PROMISE_ALLSETTLED);
			if(name == "any")
				return nat(name, N_PROMISE_ANY);
			if(name == "prototype")
				return mkobj(promiseproto);
		}
		if(v.b == N_MAP_CTOR && name == "groupBy")
			return nat(name, N_MAP_GROUPBY);
		if(v.b == N_MAP_CTOR && name == "prototype")
			return mkobj(mapproto);
		if(v.b == N_WEAKMAP_CTOR && name == "prototype")
			return mkobj(wmapproto);
		if(v.b == N_WEAKSET_CTOR && name == "prototype")
			return mkobj(wsetproto);
		if(v.b == N_SET_CTOR && name == "prototype")
			return mkobj(setproto);
		if(v.b == N_WEAKMAP_CTOR && name == "prototype")
			return mkobj(mapproto);
		if(v.b == N_WEAKSET_CTOR && name == "prototype")
			return mkobj(setproto);
		if(v.b == N_OBJECT_CTOR){
			if(name == "getOwnPropertyNames")
				return nat(name, N_OBJ_OWNNAMES);
			if(name == "keys")
				return nat(name, N_OBJ_NAMES);
			if(name == "getOwnPropertyDescriptor")
				return nat(name, N_OBJ_DESC);
			if(name == "getOwnPropertyDescriptors")
				return nat(name, N_OBJ_DESCS);
			if(name == "getPrototypeOf")
				return nat(name, N_OBJ_PROTO);
			if(name == "setPrototypeOf")
				return nat(name, N_OBJ_SETPROTO);
			if(name == "create")
				return nat(name, N_OBJ_CREATE);
			if(name == "defineProperties")
				return nat(name, N_OBJ_DEFPROPS);
			if(name == "freeze")
				return nat(name, N_OBJ_FREEZE);
			if(name == "seal")
				return nat(name, N_OBJ_SEAL);
			if(name == "preventExtensions")
				return nat(name, N_OBJ_PREVENT);
			if(name == "isExtensible")
				return nat(name, N_OBJ_ISEXT);
			if(name == "isFrozen")
				return nat(name, N_OBJ_ISFROZEN);
			if(name == "isSealed")
				return nat(name, N_OBJ_ISSEALED);
			if(name == "assign")
				return nat(name, N_OBJ_ASSIGN);
			if(name == "entries")
				return nat(name, N_OBJ_ENTRIES);
			if(name == "values")
				return nat(name, N_OBJ_VALUES);
			if(name == "keys")
				return nat(name, N_OBJ_KEYITER);
			if(name == "fromEntries")
				return nat(name, N_OBJ_FROMENTRIES);
			if(name == "is")
				return nat(name, N_OBJ_IS);
			if(name == "getOwnPropertySymbols")
				return nat(name, N_OBJ_SYMBOLS);
			if(name == "hasOwn")
				return nat(name, N_OBJ_HASOWN);
			if(name == "groupBy")
				return nat(name, N_OBJ_GROUPBY);
		}
		if(v.b == N_DATE_CTOR){
			if(name == "now")
				return nat(name, N_DATE_NOW);
			if(name == "parse")
				return nat(name, N_DATE_PARSE);
			if(name == "UTC")
				return nat(name, N_DATE_UTC);
		}
		return mkundef();
	}
	if(v.tag == JsRead->VINT || v.tag == JsRead->VREAL){
		if(numproto != nil)
			return getprop(mkobj(numproto), name);
		return mkundef();
	}
	if(v.tag == JsRead->VBOOL){
		if(boolproto != nil)
			return getprop(mkobj(boolproto), name);
		return mkundef();
	}
	if(v.tag == JsRead->VBIG){
		if(bigproto != nil)
			return getprop(mkobj(bigproto), name);
		return mkundef();
	}
	if(v.tag != JsRead->VOBJ){
		if(v.tag == JsRead->VSTR){
			if(strproto != nil && hasplain(strproto, name)){
				pv := getplain(strproto, name);
				if(pv.tag == JsRead->VOBJ &&
				   pv.o.nkind == OK_ACCESSOR){
					if(pv.o.gfn.tag == JsRead->VFUNC ||
					   pv.o.gfn.tag == VNATIVE)
						return callv(curg, currr,
							pv.o.gfn, v, nil);
					return mkundef();
				}
				return pv;
			}
			if(name == "@@iterator")
				return nat(name, N_STR_ITER);
			if(name == "hasOwnProperty")
				return nat(name, N_HASOWN);
			if(name == "propertyIsEnumerable")
				return nat(name, N_PROPENUM);
			if(name == "isPrototypeOf")
				return nat(name, N_OBJ_ISPROTO);
			if(name == "toString")
				return nat(name, N_TOSTRING);
			if(name == "valueOf")
				return nat(name, N_VALUEOF);
			if(name == "length")
				return mkint(len v.s);
			if(name == "trim")
				return nat(name, N_TRIM);
			if(name == "charAt")
				return nat(name, N_STR_CHARAT);
			if(name == "indexOf")
				return nat(name, N_STR_INDEXOF);
			if(name == "slice")
				return nat(name, N_STR_SLICE);
			if(name == "substring")
				return nat(name, N_STR_SUBSTRING);
			if(name == "toUpperCase")
				return nat(name, N_STR_UPPER);
			if(name == "toLowerCase")
				return nat(name, N_STR_LOWER);
			if(name == "split")
				return nat(name, N_STR_SPLIT);
			if(name == "includes")
				return nat(name, N_STR_INCLUDES);
			if(name == "startsWith")
				return nat(name, N_STR_STARTS);
			if(name == "endsWith")
				return nat(name, N_STR_ENDS);
			if(name == "repeat")
				return nat(name, N_STR_REPEAT);
			if(name == "concat")
				return nat(name, N_STR_CONCAT);
			if(name == "toString")
				return nat(name, N_STR_TOSTRING);
			if(name == "replace")
				return nat(name, N_STR_REPLACE);
			if(name == "lastIndexOf")
				return nat(name, N_STR_LASTINDEXOF);
			if(name == "charCodeAt")
				return nat(name, N_STR_CHARCODE);
			if(name == "padStart")
				return nat(name, N_STR_PADSTART);
			if(name == "padEnd")
				return nat(name, N_STR_PADEND);
			if(name == "substr")
				return nat(name, N_STR_SUBSTR);
			if(name == "at")
				return nat(name, N_STR_AT);
			if(name == "trimStart" || name == "trimLeft")
				return nat(name, N_STR_TRIMSTART);
			if(name == "trimEnd" || name == "trimRight")
				return nat(name, N_STR_TRIMEND);
			if(name == "toLocaleUpperCase")
				return nat(name, N_STR_LOCALEUP);
			if(name == "toLocaleLowerCase")
				return nat(name, N_STR_LOCALELOW);
			if(name == "localeCompare")
				return nat(name, N_STR_LOCALECMP);
			if(name == "normalize")
				return nat(name, N_STR_NORMALIZE);
			if(name == "search")
				return nat(name, N_STR_SEARCH);
			if(name == "match")
				return nat(name, N_STR_MATCH);
			if(name == "matchAll")
				return nat(name, N_STR_MATCHALL);
			if(name == "@@matchAll")
				return nat(name, N_STR_MATCHALL);
			if(name == "@@match")
				return nat(name, N_STR_MATCH);
			if(name == "@@search")
				return nat(name, N_STR_SEARCH);
			if(name == "@@replace")
				return nat(name, N_STR_REPLACE);
			if(name == "@@split")
				return nat(name, N_STR_SPLIT);
			if(name == "replaceAll")
				return nat(name, N_STR_REPLACEALL);
			if(name == "codePointAt")
				return nat(name, N_STR_CODEPOINT);
			if(name == "anchor")
				return nat(name, N_STR_ANCHOR);
			if(name == "big")
				return nat(name, N_STR_BIG);
			if(name == "blink")
				return nat(name, N_STR_BLINK);
			if(name == "bold")
				return nat(name, N_STR_BOLD);
			if(name == "fixed")
				return nat(name, N_STR_FIXED);
			if(name == "fontcolor")
				return nat(name, N_STR_FONTCOLOR);
			if(name == "fontsize")
				return nat(name, N_STR_FONTSIZE);
			if(name == "italics")
				return nat(name, N_STR_ITALICS);
			if(name == "link")
				return nat(name, N_STR_LINK);
			if(name == "small")
				return nat(name, N_STR_SMALL);
			if(name == "strike")
				return nat(name, N_STR_STRIKE);
			if(name == "sub")
				return nat(name, N_STR_SUB);
			if(name == "sup")
				return nat(name, N_STR_SUP);
		}
		if(name == "@@iterator")
			return nat(name, N_ARR_ITER);
		if(name == "toString")
			return nat(name, N_TOSTRING);
		if(name == "valueOf")
			return nat(name, N_VALUEOF);
		if(name == "hasOwnProperty")
			return nat(name, N_HASOWN);
		return mkundef();
	}
	o := v.o;
	if(o.nkind == OK_PLAIN && o.cls >= IN_DTF && o.cls <= IN_LOCALE)
		return intlgetprop(v, name);
	if(o.nkind == OK_PLAIN && o.cls >= TD_PDATE && o.cls <= TD_ZDT)
		return tdgetprop(v, name);
	if(o.nkind == OK_SYMBOL && name == "description"){
		dv2 := getplain(o, "@@symdesc");
		if(dv2.tag == JsRead->VSTR)
			return dv2;
		(sd3, sh3) := symdesc(o);
		if(!sh3)
			return mkundef();
		return mkstr(sd3);
	}
	if(o.nkind != OK_LIST && o.nkind != OK_PLAIN &&
	   o.nkind != OK_GLOBAL && hasplain(o, name) &&
	   !(len name >= 2 && name[0:2] == "@@")){
		pvx := getplain(o, name);
		if(pvx.tag == JsRead->VOBJ &&
		   pvx.o.nkind == OK_ACCESSOR){
			if(pvx.o.gfn.tag == JsRead->VFUNC ||
			   pvx.o.gfn.tag == VNATIVE)
				return callv(curg, currr,
					pvx.o.gfn, v, nil);
			return mkundef();
		}
		return pvx;
	}
	if(name == "constructor" && o.proto == nil &&
	   getplain(o, name).tag == JsRead->VUNDEF){
		if(o.etype != 0)
			return nat(name, errctor(o.etype));
		if(o.nkind == OK_LIST && o.takind == 0)
			return nat(name, N_ARRAY_CTOR);
		if(o.nkind == OK_PLAIN)
			return nat(name, N_OBJECT_CTOR);
	}
	case o.nkind {
	OK_DOC =>
		if(name == "getElementById")
			return nat(name, N_GETBYID);
		if(name == "querySelector")
			return nat(name, N_QUERY);
		if(name == "createElement")
			return nat(name, N_CREATE);
		if(name == "body")
			return mkelem(domroot + "/body");
	OK_ELEM =>
		if(name == "textContent")
			return mkstr(domread(o.path + "/text()"));
		if(name == "className")
			return mkstr(domattr(o.path, "class"));
		if(name == "id")
			return mkstr(domattr(o.path, "id"));
		if(name == "tagName")
			return mkstr(domread(o.path + "/.tag"));
		if(name == "classList")
			return mkclass(o.path);
		if(name == "children")
			return mklist(o.path);
		if(name == "appendChild")
			return nat(name, N_APPEND);
		if(name == "removeChild")
			return nat(name, N_REMOVE);
		if(name == "addEventListener")
			return nat(name, N_LISTEN);
	OK_CLASS =>
		if(name == "toggle")
			return nat(name, N_TOGGLE);
		if(name == "add")
			return nat(name, N_ADDCLASS);
		if(name == "remove")
			return nat(name, N_REMCLASS);
		if(name == "contains")
			return nat(name, N_CONTAINS);
	OK_LIST =>
		if(hasplain(o, name)){
			pv0 := getplain(o, name);
			if(pv0.tag == JsRead->VOBJ && pv0.o.nkind == OK_ACCESSOR){
				gv0 := pv0.o.gfn;
				if(gv0.tag == JsRead->VFUNC || gv0.tag == VNATIVE)
					return callv(curg, currr, gv0, v, nil);
				return mkundef();
			}
			return pv0;
		}
		if(name == "@@iterator")
			return nat(name, N_ARR_ITER);
		if(o.takind != 0){
			if(name == "constructor")
				return mknative(N_TA_INT8 + (o.takind - TA_INT8));
			if(name == "@@toStringTag")
				return mkstr(taname(o.takind));
			if(name == "BYTES_PER_ELEMENT")
				return mkint(tabytes(o.takind));
			if(name == "byteLength"){
				tasync(o);
				if(o.pval.tag == JsRead->VOBJ &&
				   o.pval.o.nkind == OK_ABUF &&
				   o.pval.o.tstr == "detached")
					return mkint(0);
				return mkint(o.nelem * tabytes(o.takind));
			}
			if(name == "byteOffset"){
				if(o.pval.tag == JsRead->VOBJ &&
				   o.pval.o.nkind == OK_ABUF &&
				   o.pval.o.tstr == "detached")
					return mkint(0);
				return mkint(o.off);
			}
			if(name == "buffer")
				return o.pval;
			if(name == "subarray")
				return nat(name, N_TA_SUBARRAY);
			if(name == "set")
				return nat(name, N_TA_SET);
			if(name == "slice")
				return nat(name, N_TA_SLICE);
			if(name == "toHex")
				return nat(name, N_TA_TOHEX);
			if(name == "setFromHex")
				return nat(name, N_TA_SETFROMHEX);
			if(name == "toBase64")
				return nat(name, N_TA_TOB64);
			if(name == "setFromBase64")
				return nat(name, N_TA_SETFROMB64);
		}
		if(name == "hasOwnProperty")
			return nat(name, N_HASOWN);
		if(name == "propertyIsEnumerable")
			return nat(name, N_PROPENUM);
		ni := arrayname(name);
		if(ni >= 0)
			return getindex(v, mkint(ni));
		if(name == "length" &&
		   !(o.tstr == "@@args" && hasplain(o, "@@gone_length"))){
			if(o.takind != 0)
				tasync(o);
			if(o.takind != 0 && o.pval.tag == JsRead->VOBJ &&
			   o.pval.o.nkind == OK_ABUF &&
			   o.pval.o.tstr == "detached")
				return mkint(0);
			if(o.tstr == "@@args")
				return mkint(o.off);
			return mkint(o.nelem);
		}
		# consult Array.prototype so own overrides take effect
		if(o.takind == 0 && arrproto != nil &&
		   hasplain(arrproto, name)){
			pv1 := getplain(arrproto, name);
			if(pv1.tag == JsRead->VOBJ &&
			   pv1.o.nkind == OK_ACCESSOR){
				gv1 := pv1.o.gfn;
				if(gv1.tag == JsRead->VFUNC ||
				   gv1.tag == VNATIVE)
					return callv(curg, currr, gv1, v, nil);
				return mkundef();
			}
			return pv1;
		}
		if(name == "map")
			return nat(name, N_ARR_MAP);
		if(name == "filter")
			return nat(name, N_ARR_FILTER);
		if(name == "push")
			return nat(name, N_ARR_PUSH);
		if(name == "pop")
			return nat(name, N_ARR_POP);
		if(name == "join")
			return nat(name, N_ARR_JOIN);
		if(name == "indexOf")
			return nat(name, N_ARR_INDEXOF);
		if(name == "slice")
			return nat(name, N_ARR_SLICE);
		if(name == "forEach")
			return nat(name, N_ARR_FOREACH);
		if(name == "sort")
			return nat(name, N_ARR_SORT);
		if(name == "reverse")
			return nat(name, N_ARR_REVERSE);
		if(name == "concat")
			return nat(name, N_ARR_CONCAT);
		if(name == "includes")
			return nat(name, N_ARR_INCLUDES);
		if(name == "every")
			return nat(name, N_ARR_EVERY);
		if(name == "some")
			return nat(name, N_ARR_SOME);
		if(name == "reduce")
			return nat(name, N_ARR_REDUCE);
		if(name == "reduceRight")
			return nat(name, N_ARR_REDUCER);
		if(name == "lastIndexOf")
			return nat(name, N_ARR_LASTINDEX);
		if(name == "shift")
			return nat(name, N_ARR_SHIFT);
		if(name == "unshift")
			return nat(name, N_ARR_UNSHIFT);
		if(name == "splice")
			return nat(name, N_ARR_SPLICE);
		if(name == "fill")
			return nat(name, N_ARR_FILL);
		if(name == "find")
			return nat(name, N_ARR_FIND);
		if(name == "findIndex")
			return nat(name, N_ARR_FINDINDEX);
		if(name == "copyWithin")
			return nat(name, N_ARR_COPYWITHIN);
		if(name == "at")
			return nat(name, N_ARR_AT);
		if(name == "flat")
			return nat(name, N_ARR_FLAT);
		if(name == "flatMap")
			return nat(name, N_ARR_FLATMAP);
		if(name == "entries")
			return nat(name, N_ARR_ENTRIES);
		if(name == "keys")
			return nat(name, N_ARR_KEYS);
		if(name == "values")
			return nat(name, N_ARR_VALUES);
		if(name == "findLast")
			return nat(name, N_ARR_FINDLAST);
		if(name == "findLastIndex")
			return nat(name, N_ARR_FINDLASTIDX);
		if(name == "toSpliced")
			return nat(name, N_ARR_TOSPLICED);
		if(name == "toReversed")
			return nat(name, N_ARR_TOREVERSED);
		if(name == "toSorted")
			return nat(name, N_ARR_TOSORTED);
		if(name == "with")
			return nat(name, N_ARR_WITH);
		if(name == "toLocaleString")
			return nat(name, N_ARR_TOLOCALE);
		if(name == "toString")
			return nat(name, N_ARR_TOSTRING);
	OK_PROMISE =>
		if(name == "then")
			return nat(name, N_THEN);
		if(name == "catch")
			return nat(name, N_CATCH);
		if(name == "finally")
			return nat(name, N_PROMISE_FINALLY);
	OK_RESP =>
		if(name == "text")
			return nat(name, N_TEXT);
	OK_DVIEW =>
		if(name == "byteLength")
			return mkint(o.nelem);
		if(name == "byteOffset")
			return mkint(o.off);
		if(name == "buffer")
			return o.pval;
		if(name == "getInt8")
			return nat(name, N_DV_GET8);
		if(name == "setInt8")
			return nat(name, N_DV_SET8);
		if(name == "getUint8")
			return nat(name, N_DV_GETB8);
		if(name == "setUint8")
			return nat(name, N_DV_SETB8);
		if(name == "getInt16")
			return nat(name, N_DV_GET16);
		if(name == "setInt16")
			return nat(name, N_DV_SET16);
		if(name == "getFloat16")
			return nat(name, N_DV_GETF16);
		if(name == "setFloat16")
			return nat(name, N_DV_SETF16);
		if(name == "getUint16")
			return nat(name, N_DV_GETB16);
		if(name == "setUint16")
			return nat(name, N_DV_SETB16);
		if(name == "getInt32")
			return nat(name, N_DV_GET32);
		if(name == "setInt32")
			return nat(name, N_DV_SET32);
		if(name == "getUint32")
			return nat(name, N_DV_GETB32);
		if(name == "setUint32")
			return nat(name, N_DV_SETB32);
		if(name == "getFloat32")
			return nat(name, N_DV_GETF32);
		if(name == "setFloat32")
			return nat(name, N_DV_SETF32);
		if(name == "getFloat64")
			return nat(name, N_DV_GETF64);
		if(name == "setFloat64")
			return nat(name, N_DV_SETF64);
		if(name == "getBigInt64")
			return nat(name, N_DV_GETBI64);
		if(name == "setBigInt64")
			return nat(name, N_DV_SETBI64);
		if(name == "getBigUint64")
			return nat(name, N_DV_GETBU64);
		if(name == "setBigUint64")
			return nat(name, N_DV_SETBU64);
	OK_BOUND =>
		ob := getplain(o, name);
		if(ob.tag == JsRead->VOBJ && ob.o.nkind == OK_ACCESSOR){
			gvb := ob.o.gfn;
			if(gvb.tag == JsRead->VFUNC || gvb.tag == VNATIVE)
				return callv(curg, currr, gvb, v, nil);
			return mkundef();
		}
		if(ob.tag != JsRead->VUNDEF)
			return ob;
		if((name == "name" || name == "length") &&
		   hasplain(o, "@@gone_" + name))
			return mkundef();
		if(name == "name")
			return mkstr(o.boxed);
		if(name == "length"){
			if(o.tstr == "revoke")
				return mkint(0);
			if(o.tstr == "taguard")
				return mkint(o.nelem);
			if(o.tstr != "")
				return mkint(arityof(o.boxed));
			return mkint(1);
		}
		if(name == "call")
			return mknative(N_FUNC_CALL);
		if(name == "apply")
			return mknative(N_FUNC_APPLY);
		if(name == "bind")
			return mknative(N_FUNC_BIND);
		if(name == "hasOwnProperty")
			return nat(name, N_HASOWN);
		if(name == "propertyIsEnumerable")
			return nat(name, N_PROPENUM);
		if(name == "caller" || name == "arguments")
			typethrow("caller and arguments are not accessible");
		if(funcproto != nil){
			pp := getplain(funcproto, name);
			if(pp.tag == JsRead->VOBJ && pp.o.nkind == OK_ACCESSOR){
				gv := pp.o.gfn;
				if(gv.tag == JsRead->VFUNC || gv.tag == VNATIVE)
					return callv(curg, currr, gv, v, nil);
			}
			if(pp.tag != JsRead->VUNDEF)
				return pp;
		}
	return mkundef();
	OK_REGEX =>
		if(hasplain(o, name)){
			pv := getplain(o, name);
			if(pv.tag == JsRead->VOBJ &&
			   pv.o.nkind == OK_ACCESSOR){
				if(pv.o.gfn.tag == JsRead->VFUNC ||
				   pv.o.gfn.tag == VNATIVE)
					return callv(curg, currr,
						pv.o.gfn, v, nil);
				return mkundef();
			}
			return pv;
		}
		if(o.proto != nil){
			pv9 := protochainget(o.proto, name, v);
			if(pv9.tag != JsRead->VUNDEF)
				return pv9;
		}
		if(name == "source")
			return mkstr(o.boxed);
		if(name == "flags")
			return mkstr(regflagsstr(v));
		if(name == "toString")
			return nat(name, N_REGEX_TOSTRING);
		if(name == "global")
			return mkbool((o.off & 1) != 0);
		if(name == "ignoreCase")
			return mkbool((o.off & 2) != 0);
		if(name == "multiline")
			return mkbool((o.off & 4) != 0);
		if(name == "dotAll")
			return mkbool((o.off & 8) != 0);
		if(name == "unicode")
			return mkbool((o.off & 16) != 0);
		if(name == "unicodeSets")
			return mkbool((o.off & 128) != 0);
		if(name == "sticky")
			return mkbool((o.off & 32) != 0);
		if(name == "hasIndices")
			return mkbool((o.off & 64) != 0);
		if(name == "lastIndex")
			return mkint(o.nelem);
		if(name == "test")
			return nat(name, N_REGEX_TEST);
		if(name == "exec")
			return nat(name, N_REGEX_EXEC);
		if(name == "toString")
			return nat(name, N_REGEX_TOSTRING);
		if(name == "@@match")
			return nat(name, N_REGEX_SYM_MATCH);
		if(name == "@@replace")
			return nat(name, N_REGEX_SYM_REPLACE);
		if(name == "@@search")
			return nat(name, N_REGEX_SYM_SEARCH);
		if(name == "@@split")
			return nat(name, N_REGEX_SYM_SPLIT);
			if(name == "@@matchAll")
				return nat(name, N_REGEX_SYM_MATCHALL);
	OK_ABUF =>
		if(hasplain(o, name)){
			pv := getplain(o, name);
			if(pv.tag == JsRead->VOBJ &&
			   pv.o.nkind == OK_ACCESSOR){
				if(pv.o.gfn.tag == JsRead->VFUNC ||
				   pv.o.gfn.tag == VNATIVE)
					return callv(curg, currr,
						pv.o.gfn, v, nil);
				return mkundef();
			}
			return pv;
		}
		if(name == "constructor"){
			if(o.tstr == "shared")
				return mknative(N_SAB_CTOR);
			return mknative(N_ABUF_CTOR);
		}
		if(name == "byteLength")
			return mkint(o.off);
		if(name == "maxByteLength")
			return mkint(o.nelem);
		if(name == "resizable")
			return mkbool(o.refkind != 0 && o.tstr != "detached");
		if(name == "detached")
			return mkbool(o.tstr == "detached");
		if(name == "resize")
			return nat(name, N_ABUF_RESIZE);
		if(name == "transfer")
			return nat(name, N_ABUF_TRANSFER);
		if(name == "transferToFixedLength")
			return nat(name, N_ABUF_TRANSFERFIXED);
		if(name == "transferToImmutable")
			return nat(name, N_ABUF_TRANSFERIMM);
		if(o.tstr == "shared"){
			if(name == "grow")
				return nat(name, N_SAB_GROW);
			if(name == "maxByteLength")
				return nat(name, N_SAB_MAXLEN);
			if(name == "growable")
				return mkbool(o.refkind != 0);
			if(name == "@@toStringTag")
				return mkstr("SharedArrayBuffer");
		}
		if(name == "slice"){
			if(o.tstr == "shared")
				return nat(name, N_SAB_SLICE);
			return nat(name, N_ABUF_SLICE);
		}
	OK_GEN =>
		if(name == "next")
			return nat(name, N_GEN_NEXT);
		if(name == "return")
			return nat(name, N_GEN_RETURN);
		if(name == "throw")
			return nat(name, N_GEN_THROW);
		if(name == "@@iterator")
			return nat(name, N_VALUEOF);
		if(name == "@@asyncIterator")
			return nat(name, N_VALUEOF);
		if(iterproto != nil)
			return getprop(mkobj(iterproto), name);
		return mkundef();
	OK_ITER =>
		if(name == "next")
			return nat(name, N_ITER_NEXTF);
		if(name == "return")
			return nat(name, N_ITER_RETURN);
		if(name == "@@iterator")
			return nat(name, N_VALUEOF);
		if(name == "map")
			return nat(name, N_ITER_MAP);
		if(name == "filter")
			return nat(name, N_ITER_FILTER);
		if(name == "take")
			return nat(name, N_ITER_TAKE);
		if(name == "drop")
			return nat(name, N_ITER_DROP);
		if(name == "flatMap")
			return nat(name, N_ITER_FLATMAP);
		if(name == "reduce")
			return nat(name, N_ITER_REDUCE);
		if(name == "toArray")
			return nat(name, N_ITER_TOARRAY);
		if(name == "forEach")
			return nat(name, N_ITER_FOREACH);
		if(name == "some")
			return nat(name, N_ITER_SOME);
		if(name == "every")
			return nat(name, N_ITER_EVERY);
		if(name == "find")
			return nat(name, N_ITER_FIND);
	OK_MAP =>
		if(o.refkind == 1){
			q := o.proto;
			if(q != nil)
				return getprop(mkobj(q), name);
			return mkundef();
		}
		if(name == "size")
			return mkint(o.nelem);
		if(name == "set")
			return nat(name, N_MAP_SET);
		if(name == "get")
			return nat(name, N_MAP_GET);
		if(name == "has")
			return nat(name, N_MAP_HAS);
		if(name == "delete")
			return nat(name, N_MAP_DELETE);
		if(name == "clear")
			return nat(name, N_MAP_CLEAR);
		if(name == "forEach")
			return nat(name, N_MAP_FOREACH);
		if(name == "entries" || name == "@@iterator")
			return nat(name, N_MAP_ENTRIES);
		if(name == "keys")
			return nat(name, N_MAP_KEYS);
		if(name == "values")
			return nat(name, N_MAP_VALUES);
		if(name == "getOrInsert")
			return nat(name, N_MAP_GETORINSERT);
		if(name == "getOrInsertComputed")
			return nat(name, N_MAP_GETORINSERTCOMPUTED);
	OK_SET =>
		if(o.refkind == 1){
			q := o.proto;
			if(q != nil)
				return getprop(mkobj(q), name);
			return mkundef();
		}
		if(name == "size")
			return mkint(o.nelem);
		if(name == "add")
			return nat(name, N_SET_ADD);
		if(name == "has")
			return nat(name, N_SET_HAS);
		if(name == "delete")
			return nat(name, N_SET_DELETE);
		if(name == "clear")
			return nat(name, N_SET_CLEAR);
		if(name == "forEach")
			return nat(name, N_SET_FOREACH);
		if(name == "entries")
			return nat(name, N_SET_ENTRIES);
		if(name == "keys" || name == "@@iterator")
			return nat(name, N_SET_KEYS);
		if(name == "values")
			return nat(name, N_SET_VALUES);
		if(name == "union")
			return nat(name, N_SET_UNION);
		if(name == "intersection")
			return nat(name, N_SET_INTERSECTION);
		if(name == "difference")
			return nat(name, N_SET_DIFFERENCE);
		if(name == "symmetricDifference")
			return nat(name, N_SET_SYMMETRIC);
		if(name == "isSubsetOf")
			return nat(name, N_SET_ISSUBSET);
		if(name == "isSupersetOf")
			return nat(name, N_SET_ISSUPERSET);
		if(name == "isDisjointFrom")
			return nat(name, N_SET_ISDISJOINT);
	OK_DATE =>
		if(name == "getTime" || name == "valueOf")
			return nat(name, N_DATE_GETTIME);
		if(name == "toISOString")
			return nat(name, N_DATE_ISO);
		if(name == "toJSON")
			return nat(name, N_DATE_TOJSON);
		if(name == "getFullYear" || name == "getUTCFullYear")
			return nat(name, N_DATE_YEAR);
		if(name == "getMonth" || name == "getUTCMonth")
			return nat(name, N_DATE_MONTH);
		if(name == "getDate" || name == "getUTCDate")
			return nat(name, N_DATE_DAY);
		if(name == "getDay" || name == "getUTCDay")
			return nat(name, N_DATE_WEEKDAY);
		if(name == "getHours" || name == "getUTCHours")
			return nat(name, N_DATE_HOURS);
		if(name == "getMinutes" || name == "getUTCMinutes")
			return nat(name, N_DATE_MINS);
		if(name == "getSeconds" || name == "getUTCSeconds")
			return nat(name, N_DATE_SECS);
		if(name == "getMilliseconds" || name == "getUTCMilliseconds")
			return nat(name, N_DATE_MS);
		if(name == "getTimezoneOffset")
			return nat(name, N_DATE_TZOFF);
		if(name == "getYear")
			return nat(name, N_DATE_GETYEAR);
		if(name == "setTime")
			return nat(name, N_DATE_SETTIME);
		if(name == "setYear")
			return nat(name, N_DATE_SETYEAR);
		if(name == "setFullYear" || name == "setUTCFullYear")
			return nat(name, N_DATE_SETFULL);
		if(name == "setMonth" || name == "setUTCMonth")
			return nat(name, N_DATE_SETMONTH);
		if(name == "setDate" || name == "setUTCDate")
			return nat(name, N_DATE_SETDATE);
		if(name == "setHours" || name == "setUTCHours")
			return nat(name, N_DATE_SETHOURS);
		if(name == "setMinutes" || name == "setUTCMinutes")
			return nat(name, N_DATE_SETMINS);
		if(name == "setSeconds" || name == "setUTCSeconds")
			return nat(name, N_DATE_SETSECS);
		if(name == "setMilliseconds" || name == "setUTCMilliseconds")
			return nat(name, N_DATE_SETMS);
		if(name == "toUTCString" || name == "toGMTString")
			return nat(name, N_DATE_UTCSTR);
		if(name == "toDateString")
			return nat(name, N_DATE_DATESTR);
		if(name == "toTimeString")
			return nat(name, N_DATE_TIMESTR);
		if(name == "toLocaleString" || name == "toLocaleDateString" ||
		   name == "toLocaleTimeString")
			return nat(name, N_DATE_LOCALESTR);
	OK_PLAIN =>
		pv := getplain(o, name);
		if(pv.tag == JsRead->VOBJ && pv.o.nkind == OK_ACCESSOR){
			gv := pv.o.gfn;
			if(gv.tag == JsRead->VFUNC || gv.tag == VNATIVE)
				return callv(curg, currr, gv, v, nil);
			return mkundef();
		}
		if(pv.tag == JsRead->VUNDEF){
			if(o.nullproto != 0)
				return mkundef();
			q := o.proto;
			if(q == nil)
				q = objproto;
			for(depth := 0; depth < 32 && q != nil; depth++){
				if(q.nkind != OK_PLAIN){
					pp2 := getprop(mkobj(q), name);
					if(pp2.tag != JsRead->VUNDEF)
						return pp2;
					q = q.proto;
					continue;
				}
				pp := getplain(q, name);
				if(pp.tag == JsRead->VOBJ && pp.o.nkind == OK_ACCESSOR){
					gv := pp.o.gfn;
					if(gv.tag == JsRead->VFUNC || gv.tag == VNATIVE)
						return callv(curg, currr, gv, v, nil);
					return mkundef();
				}
				if(pp.tag != JsRead->VUNDEF)
					return pp;
				q = q.proto;
			}
			if(o.proto != nil && objproto != nil && o.proto != objproto){
				pp := getplain(objproto, name);
				if(pp.tag == JsRead->VOBJ && pp.o.nkind == OK_ACCESSOR){
					gv := pp.o.gfn;
					if(gv.tag == JsRead->VFUNC || gv.tag == VNATIVE)
						return callv(curg, currr, gv, v, nil);
					return mkundef();
				}
				if(pp.tag != JsRead->VUNDEF)
					return pp;
			}
		}
		if(pv.tag == JsRead->VUNDEF){
			if(o.nullproto != 0)
				return mkundef();
			if(name == "toString")
				return nat(name, N_TOSTRING);
			if(name == "valueOf")
				return nat(name, N_VALUEOF);
			if(name == "hasOwnProperty")
				return nat(name, N_HASOWN);
			if(name == "propertyIsEnumerable")
				return nat(name, N_PROPENUM);
		}
		return pv;
	}
	q := o.proto;
	if(q == nil){
		case o.nkind {
		OK_PROMISE => q = promiseproto;
		OK_MAP => q = mapproto;
		OK_SET => q = setproto;
		OK_REGEX => q = regexproto;
		OK_DATE => q = dateproto;
		OK_DVIEW => q = dvproto;
		OK_ABUF => q = abufproto;
		OK_LIST => q = arrproto;
		OK_ITER => q = iterproto;
		OK_SYMBOL => q = symproto;
		* => q = objproto;
		}
	}
	if(q != nil && q != o)
		return getprop(mkobj(q), name);
	if(name == "toString")
		return nat(name, N_TOSTRING);
	if(name == "valueOf")
		return nat(name, N_VALUEOF);
	if(name == "hasOwnProperty")
		return nat(name, N_HASOWN);
	if(name == "propertyIsEnumerable")
		return nat(name, N_PROPENUM);
	if(name == "isPrototypeOf")
		return nat(name, N_OBJ_ISPROTO);
	return mkundef();
}

setprop(v: JsRead->V, name: string, val: JsRead->V)
{
	setok = 1;
	if(v.tag == JsRead->VOBJ && v.o.isns != 0){
		setok = 0;
		return;
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_GLOBAL){
		setg(curg, name, val);
		return;
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_REGEX){
		if(name == "lastIndex"){
			n := int numval(toprim(curg, currr, val, "number"));
			if(n < 0)
				n = 0;
			v.o.nelem = n;
		}else
			setplain(v.o, name, val);
		return;
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_PROXY){
		tr := proxytrap(v, "set");
		if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
			four := array[4] of JsRead->V;
			four[0] = v.o.pval;
			four[1] = mkstr(name);
			four[2] = val;
			four[3] = v;
			sb := truthy(callv(curg, currr, tr, v.o.gfn,
				four));
			if(!sb){
				setok = 0;
				if(curstrict != 0)
					typethrow("proxy set returned false");
				return;
			}
			tv := v.o.pval;
			if(!inv_own(tv, name) && inv_frozen(tv))
				typethrow("proxy set invariant");
			if(inv_own(tv, name)){
				fl := inv_flags(tv, name);
				raw := inv_get(tv, name);
				if(raw.tag == JsRead->VOBJ &&
				   raw.o.nkind == OK_ACCESSOR){
					if((fl & P_NONCONF) != 0 &&
					   raw.o.sfn.tag != JsRead->VFUNC &&
					   raw.o.sfn.tag != VNATIVE)
						typethrow("proxy set invariant");
				}else if((fl & P_NONCONF) != 0 &&
				   (fl & P_NONWRITE) != 0 &&
				   !sameval(val, raw))
					typethrow("proxy set invariant");
			}
			return;
		}
		if(!proxy_ordinary_set(v, name, val)){
			setok = 0;
			if(curstrict != 0)
				typethrow("attempt to set a readonly property");
		}
		return;
	}
	if(v.tag == JsRead->VFUNC){
		fpv := getfprop(v.f, name);
		if(fpv.tag == JsRead->VOBJ &&
		   fpv.o.nkind == OK_ACCESSOR){
			if(fpv.o.sfn.tag == JsRead->VFUNC ||
			   fpv.o.sfn.tag == VNATIVE)
				callv(curg, currr, fpv.o.sfn, v,
					array[1] of {* => val});
			else if(curstrict != 0)
				typethrow("property has no setter");
			return;
		}
		if(hasfprop(v.f, name) &&
		   (fpfget(v.f, name) & P_NONWRITE) != 0){
			if(curstrict != 0)
				typethrow("attempt to set a readonly property");
			return;
		}
		if((name == "name" || name == "length") && !hasfprop(v.f, name)){
			if(curstrict != 0)
				typethrow("attempt to set a readonly property");
			return;
		}
		setfprop(v.f, name, val);
		return;
	}
	if(v.tag == VNATIVE){
		np9 := getnatprop(v.b);
		if(hasplain(np9, name)){
			raw9 := getplain(np9, name);
			if(raw9.tag == JsRead->VOBJ &&
			   raw9.o.nkind == OK_ACCESSOR){
				if(raw9.o.sfn.tag == JsRead->VFUNC ||
				   raw9.o.sfn.tag == VNATIVE){
					one9 := array[1] of JsRead->V;
					one9[0] = val;
					callv(curg, currr, raw9.o.sfn, v, one9);
					return;
				}
				setok = 0;
				if(curstrict != 0)
					typethrow("attempt to set a readonly property");
				return;
			}
		}
		if(name == "name" || name == "length" ||
		   name == "prototype" ||
		   (hasplain(np9, name) &&
		    (propflags(np9, name) & P_NONWRITE) != 0)){
			setok = 0;
			if(curstrict != 0)
				typethrow("attempt to set a readonly property");
			return;
		}
		setplain(np9, name, val);
		return;
	}
	if(v.tag != JsRead->VOBJ){
		setok = 0;
		if(curstrict != 0)
			typethrow("cannot set property on a primitive value");
		return;
	}
	o := v.o;
	if(name == "__proto__" && !hasplain(o, "__proto__")){
		if(val.tag == JsRead->VNULL)
			o.nullproto = 1;
		else if(val.tag == JsRead->VOBJ){
			o.proto = val.o;
			o.nullproto = 0;
		}
		return;
	}
	if(o.nkind == OK_BOX){
		if(o.pval.tag == JsRead->VSTR){
			bi := arrayname(name);
			if(name == "length" ||
			   (bi >= 0 && bi < len o.pval.s)){
				setok = 0;
				if(curstrict != 0)
					typethrow("Cannot assign to read only property");
				return;
			}
		}
		setplain(o, name, val);
		return;
	}
	if(o.nkind == OK_BOUND){
		if(name == "name" || name == "length"){
			if(curstrict != 0)
				typethrow("attempt to set a readonly property");
			return;
		}
		setplain(o, name, val);
		return;
	}
	case o.nkind {
	OK_ELEM =>
		if(o.path == ""){
			setplain(o, name, val);
			return;
		}
		if(name == "textContent")
			domwrite(o.path + "/text()", strval(val));
		else if(name == "className")
			domsetattr(o.path, "class", strval(val));
		else if(name == "id")
			domsetattr(o.path, "id", strval(val));
		else
			setplain(o, name, val);
	OK_LIST =>
		if(name == "length" && o.takind == 0){
			if((pfget(o, "@@length") & P_NONWRITE) != 0){
				if(curstrict != 0)
					typethrow("attempt to set a readonly property");
				return;
			}
			x := numval(toprim(curg, currr, val, "number"));
			if(isnanx(x) || x < 0.0 || x > 4294967295.0 ||
			   x > 1000000.0)
				errthrow(E_RANGE, "Invalid array length");
			if(real truncr(x) != x)
				errthrow(E_RANGE, "Invalid array length");
			n := truncr(x);
			if(n < o.nelem){
				stop := n;
				for(dj := n; dj < o.nelem; dj++){
					ek9 := elemkey(dj);
					if(hasplain(o, ek9) &&
					   (pfget(o, ek9) & P_NONCONF) != 0)
						stop = dj + 1;
				}
				if(stop < o.nelem){
					o.nelem = stop;
					drop_elemprops(o, stop);
				}
				if(stop > n && curstrict != 0){
					setplain(o, "@@length",
						mkint(o.nelem));
					typethrow("cannot delete a non-configurable element");
				}
			}else{
				for(j9b := o.nelem; j9b < n; j9b++)
					setplain(o, holekey(j9b), mkbool(1));
				ensure_len(o, n);
			}
			setplain(o, "@@length", mkint(o.nelem));
			return;
		}
		ni := arrayname(name);
		if(ni >= 0){
			ek := elemkey(ni);
			if(hasplain(o, ek)){
				ev := getplain(o, ek);
				if(ev.tag == JsRead->VOBJ &&
				   ev.o.nkind == OK_ACCESSOR){
					if(ev.o.sfn.tag == JsRead->VFUNC ||
					   ev.o.sfn.tag == VNATIVE)
						callv(curg, currr, ev.o.sfn, v,
							array[1] of {* => val});
					else if(curstrict != 0)
						typethrow("property has no setter");
					return;
				}
				if((pfget(o, ek) & P_NONWRITE) != 0){
					if(curstrict != 0)
						typethrow("attempt to set a readonly property");
					return;
				}
				setplain(o, ek, val);
			}
			if(ni >= o.nelem && o.frozen != 0){
				if(curstrict != 0)
					typethrow("object is not extensible");
				return;
			}
			if(o.takind != 0){
				if(ni >= o.nelem)
					return;
				val = tacoerce(o.takind, val);
				o.elems[ni] = val;
				bb := tahasbuf(o);
				if(bb != nil)
					taenc1(bb, o.off +
						ni * tabytes(o.takind),
						o.takind, val);
				return;
			}
			for(j9c := o.nelem; j9c < ni; j9c++)
				setplain(o, holekey(j9c), mkbool(1));
			ensure_len(o, ni + 1);
			o.elems[ni] = val;
			if(o.takind != 0){
				bb := tahasbuf(o);
				if(bb != nil)
					taenc1(bb, o.off +
						ni * tabytes(o.takind),
						o.takind, val);
			}
			delprop(mkobj(o), mkstr(holekey(ni)));
			return;
		}
		pv2 := getplain(o, name);
		if(pv2.tag == JsRead->VOBJ && pv2.o.nkind == OK_ACCESSOR){
			if(pv2.o.sfn.tag == JsRead->VFUNC ||
			   pv2.o.sfn.tag == VNATIVE)
				callv(curg, currr, pv2.o.sfn, v,
					array[1] of {* => val});
			else if(curstrict != 0)
				typethrow("property has no setter");
			return;
		}
		if(hasplain(o, name) &&
		   (pfget(o, name) & P_NONWRITE) != 0){
			if(curstrict != 0)
				typethrow("attempt to set a readonly property");
			return;
		}
		if(!hasplain(o, name) && o.frozen != 0){
			if(curstrict != 0)
				typethrow("object is not extensible");
			return;
		}
		setplain(o, name, val);
	OK_PLAIN =>
		pv := getplain(o, name);
		if(pv.tag == JsRead->VOBJ && pv.o.nkind == OK_ACCESSOR){
			sv := pv.o.sfn;
			if(sv.tag == JsRead->VFUNC || sv.tag == VNATIVE){
				callv(curg, currr, sv, v, array[1] of {* => val});
				return;
			}
			if(curstrict != 0)
				typethrow("property has no setter");
			return;
		}
		if(hasplain(o, name) && (pfget(o, name) & P_NONWRITE) != 0){
			if(curstrict != 0)
				typethrow("attempt to set a readonly property");
			return;
		}
		if(!hasplain(o, name) && o.frozen != 0){
			if(curstrict != 0)
				typethrow("object is not extensible");
			return;
		}
		if(pv.tag == JsRead->VUNDEF && o.proto != nil){
			q := o.proto;
			for(depth := 0; depth < 32 && q != nil; depth++){
				pp := getplain(q, name);
				if(pp.tag == JsRead->VOBJ && pp.o.nkind == OK_ACCESSOR){
					sv := pp.o.sfn;
					if(sv.tag == JsRead->VFUNC || sv.tag == VNATIVE)
						callv(curg, currr, sv, v, array[1] of {* => val});
					if(curstrict != 0)
						typethrow("property has no setter");
					return;
				}
				if(pp.tag != JsRead->VUNDEF){
					if((pfget(q, name) & P_NONWRITE) != 0){
						if(curstrict != 0)
							typethrow("attempt to set a readonly property");
						return;
					}
					break;
				}
				q = q.proto;
			}
		}
		setplain(o, name, val);
	* =>
		setplain(o, name, val);
	}
}

hexdig(c: int): int
{
	if(c >= '0' && c <= '9')
		return c - '0';
	if(c >= 'A' && c <= 'F')
		return c - 'A' + 10;
	if(c >= 'a' && c <= 'f')
		return c - 'a' + 10;
	return -1;
}

uriunreserved(c: int, comp: int): int
{
	if((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
	   (c >= '0' && c <= '9') || c == '-' || c == '_' ||
	   c == '.' || c == '!' || c == '~' || c == '*' || c == 39 ||
	   c == '(' || c == ')')
		return 1;
	if(!comp && (c == ';' || c == '/' || c == '?' || c == ':' ||
	   c == '@' || c == '&' || c == '=' || c == '+' || c == '$' ||
	   c == ',' || c == '#'))
		return 1;
	return 0;
}

urienc(s: string, comp: int): string
{
	hex := "0123456789ABCDEF";
	out := "";
	for(i := 0; i < len s; i++){
		c := int s[i];
		if(uriunreserved(c, comp))
			out += s[i:i+1];
		else{
			c = c & 255;
			out += "%" + hex[c/16:c/16+1] + hex[c%16:c%16+1];
		}
	}
	return out;
}

uridec(s: string, comp: int): string
{
	out := "";
	i := 0;
	while(i < len s){
		if(s[i] != '%'){
			out += s[i:i+1];
			i++;
			continue;
		}
		if(i + 2 >= len s)
			errthrow(E_URI, "URI malformed");
		hi := hexdig(int s[i+1]);
		lo := hexdig(int s[i+2]);
		if(hi < 0 || lo < 0)
			errthrow(E_URI, "URI malformed");
		b := hi * 16 + lo;
		if(!comp && (b == ';' || b == '/' || b == '?' || b == ':' ||
		   b == '@' || b == '&' || b == '=' || b == '+' || b == '$' ||
		   b == ',' || b == '#')){
			out += s[i:i+3];
			i += 3;
			continue;
		}
		if(b < 128){
			out += sys->sprint("%c", b);
			i += 3;
			continue;
		}
		need := -1;
		if(b >= 194 && b <= 223)
			need = 1;
		else if(b >= 224 && b <= 239)
			need = 2;
		else if(b >= 240 && b <= 244)
			need = 3;
		if(need < 0)
			errthrow(E_URI, "URI malformed");
		bs := array[4] of int;
		bs[0] = b;
		j := i;
		for(k := 1; k <= need; k++){
			j += 3;
			if(j + 2 >= len s || s[j] != '%')
				errthrow(E_URI, "URI malformed");
			h2 := hexdig(int s[j+1]);
			l2 := hexdig(int s[j+2]);
			if(h2 < 0 || l2 < 0)
				errthrow(E_URI, "URI malformed");
			c2 := h2 * 16 + l2;
			if((c2 & 192) != 128)
				errthrow(E_URI, "URI malformed");
			bs[k] = c2;
		}
		if(b == 224 && bs[1] < 160)
			errthrow(E_URI, "URI malformed");
		if(b == 237 && bs[1] > 159)
			errthrow(E_URI, "URI malformed");
		if(b == 240 && bs[1] < 144)
			errthrow(E_URI, "URI malformed");
		if(b == 244 && bs[1] > 143)
			errthrow(E_URI, "URI malformed");
		for(k = 0; k <= need; k++)
			out += sys->sprint("%c", bs[k]);
		i = j + 3;
	}
	return out;
}

# leading/trailing JavaScript whitespace, UTF-8 aware
wscp(s: string, i: int): (int, int)
{
	c := int s[i];
	if(c == ' ' || (c >= 9 && c <= 13) || c == 16rA0 || c == 16r1680 ||
	   (c >= 16r2000 && c <= 16r200A) || c == 16r2028 ||
	   c == 16r2029 || c == 16r202F || c == 16r205F ||
	   c == 16r3000 || c == 16rFEFF)
		return (1, 1);
	return (0, 1);
}

trim(s: string): string
{
	i := 0;
	while(i < len s){
		(w, k) := wscp(s, i);
		if(!w)
			break;
		i += k;
	}
	last := i;
	j := i;
	while(j < len s){
		(w, k) := wscp(s, j);
		if(!w)
			last = j + k;
		j += k;
	}
	return s[i:last];
}

# webfs(4): clone gives a connection, ctl takes the URL, body is the reply
webget(url: string): (string, int)
{
	cf := sys->open("/n/web/clone", Sys->ORDWR);
	if(cf == nil){
		sys->print("jsvm: web clone: %r\n");
		return ("", 0);
	}
	buf := array[64] of byte;
	n := sys->read(cf, buf, len buf);
	if(n <= 0)
		return ("", 0);
	nid := trim(string buf[0:n]);
	req := array of byte ("url " + url);
	if(sys->write(cf, req, len req) < 0){
		sys->print("jsvm: web ctl write: %r\n");
		return ("", 0);
	}
	bf := sys->open("/n/web/" + nid + "/body", Sys->OREAD);
	if(bf == nil){
		sys->print("jsvm: web body: %r\n");
		return ("", 0);
	}
	body := array[65536] of byte;
	tot := 0;
	for(;;){
		k := sys->read(bf, body[tot:], len body - tot);
		if(k <= 0)
			break;
		tot += k;
		if(tot == len body)
			break;
	}
	return (string body[0:tot], 1);
}

mkint2(s: string): JsRead->V
{
	n := 0;
	sign := 1;
	i := 0;
	if(len s > 0 && s[0] == '-'){
		sign = -1;
		i = 1;
	}
	for(; i < len s; i++){
		if(s[i] < '0' || s[i] > '9')
			break;
		n = n * 10 + int s[i] - '0';
	}
	return mkint(sign * n);
}

# days since 1970-01-01 from a civil date (Hinnant's algorithm)
daysfrom(y: int, m: int, d: int): int
{
	if(m <= 2)
		y--;
	era := y / 400;
	if(y < 0 && y % 400 != 0)
		era--;
	yoe := y - era * 400;
	mp := m - 3;
	if(m <= 2)
		mp = m + 9;
	doy := (153 * mp + 2) / 5 + d - 1;
	doe := yoe * 365 + yoe / 4 - yoe / 100 + doy;
	return era * 146097 + doe - 719468;
}

# civil date from days since 1970-01-01
civilfrom(z: int): (int, int, int)
{
	z += 719468;
	era := z / 146097;
	if(z < 0 && z % 146097 != 0)
		era--;
	doe := z - era * 146097;
	yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
	y := yoe + era * 400;
	doy := doe - (365 * yoe + yoe / 4 - yoe / 100);
	mp := (5 * doy + 2) / 153;
	d := doy - (153 * mp + 2) / 5 + 1;
	m := mp - 9;
	if(mp < 10)
		m = mp + 3;
	if(m <= 2)
		y++;
	return (y, m, d);
}

nowms(): real
{
	return real daytime->now() * 1000.0;
}

dateparts(ms: real): (int, int, int, int, int, int, int, int)
{
	msb := big ms;
	days := int (msb / big 86400000);
	if(msb < big 0 && msb % big 86400000 != big 0)
		days--;
	rem := int (msb - big days * big 86400000);
	(y, mo, d) := civilfrom(days);
	wd := (days % 7 + 11) % 7;	# 1970-01-01 was Thursday (4)
	h := rem / 3600000;
	mi := rem / 60000 % 60;
	s := rem / 1000 % 60;
	mm := rem % 1000;
	return (y, mo, d, h, mi, s, mm, wd);
}

# "YYYY-MM-DD" or "YYYY-MM-DDTHH:MM:SS[.mmm]Z"
parseiso(s: string): real
{
	if(len s < 10)
		return 0.0;
	y := int s[0:4];
	mo := int s[5:7];
	d := int s[8:10];
	days := daysfrom(y, mo, d);
	ms := big days * big 86400000;
	if(len s >= 19 && (s[10] == 'T' || s[10] == ' ')){
		h := int s[11:13];
		mi := int s[14:16];
		se := int s[17:19];
		ms += big (h * 3600 + mi * 60 + se) * big 1000;
	}
	return real ms;
}

strcmp2(a: string, b: string): int
{
	n := len a;
	if(len b < n)
		n = len b;
	for(i := 0; i < n; i++){
		if(a[i] < b[i])
			return -1;
		if(a[i] > b[i])
			return 1;
	}
	if(len a < len b)
		return -1;
	if(len a > len b)
		return 1;
	return 0;
}

veq(a: JsRead->V, b: JsRead->V): int
{
	if(a.tag == JsRead->VINT && b.tag == JsRead->VINT)
		return a.b == b.b;
	if((a.tag == JsRead->VINT || a.tag == JsRead->VREAL) &&
	   (b.tag == JsRead->VINT || b.tag == JsRead->VREAL)){
		x := numval(a);
		y := numval(b);
		if(isnanx(x) || isnanx(y))
			return 0;
		return x == y;
	}
	if(a.tag != b.tag)
		return 0;
	if(a.tag == JsRead->VBIG && b.tag == JsRead->VBIG){
		if((a.g != nil && a.g.w != 0) || (b.g != nil && b.g.w != 0)){
			ag := a.g;
			bg := b.g;
			if(ag == nil || ag.w == 0)
				ag = wbfrombig(a.bigv);
			if(bg == nil || bg.w == 0)
				bg = wbfrombig(b.bigv);
			return wbcmp(ag, bg) == 0;
		}
		return a.bigv == b.bigv;
	}
	if(a.tag == JsRead->VBIG && (b.tag == JsRead->VINT || b.tag == JsRead->VBOOL))
		return a.bigv == tobig(b);
	if((a.tag == JsRead->VINT || a.tag == JsRead->VBOOL) && b.tag == JsRead->VBIG)
		return tobig(a) == b.bigv;
	if(a.tag == VNATIVE)
		return a.b == b.b;
	if(a.tag == JsRead->VFUNC)
		return a.f == b.f;
	case a.tag {
	JsRead->VUNDEF or JsRead->VNULL => return 1;
	JsRead->VBOOL => return a.b == b.b;
	JsRead->VSTR => return a.s == b.s;
	JsRead->VOBJ => return a.o == b.o;
	}
	return 0;
}

truthy(v: JsRead->V): int
{
	if(v.tag == JsRead->VUNDEF || v.tag == JsRead->VNULL)
		return 0;
	if(v.tag == JsRead->VBOOL)
		return v.b;
	if(v.tag == JsRead->VINT)
		return v.b != 0;
	if(v.tag == JsRead->VREAL){
		if(isnanx(v.r))
			return 0;
		return v.r != 0.0;
	}
	if(v.tag == JsRead->VSTR)
		return v.s != "";
	if(v.tag == JsRead->VBIG)
		return v.bigv != big 0;
	return 1;
}

# auto-length typed array: refresh length/elements from the buffer size
tasync(o: ref JsRead->Obj)
{
	if(o.takind == 0 || o.etype != 1)
		return;
	if(o.pval.tag != JsRead->VOBJ || o.pval.o.nkind != OK_ABUF)
		return;
	bd := o.pval.o;
	if(bd.tstr == "detached")
		return;
	nb := tabytes(o.takind);
	n := (bd.off - o.off) / nb;
	if(n < 0)
		n = 0;
	if(n == o.nelem)
		return;
	ne := array[n] of JsRead->V;
	for(i := 0; i < n; i++){
		if(o.off + i * nb < bd.off &&
		   o.off + i * nb < len bd.elems)
			ne[i] = tadec1(bd, o.off + i * nb, o.takind);
		else if(o.takind == TA_BIGINT64 ||
		        o.takind == TA_BIGUINT64)
			ne[i] = mkbig(big 0);
		else
			ne[i] = mkint(0);
	}
	o.elems = ne;
	o.nelem = n;
}

getindex(v: JsRead->V, key: JsRead->V): JsRead->V
{
	if(v.tag == JsRead->VUNDEF)
		typethrow("undefined has no properties");
	if(v.tag == JsRead->VNULL)
		typethrow("null has no properties");
	kd := key;
	if(kd.tag == JsRead->VOBJ && kd.o.nkind == OK_BOX)
		kd = kd.o.pval;
	if(kd.tag == JsRead->VOBJ && kd.o.nkind == OK_SYMBOL){
		v: JsRead->V;
		v.tag = JsRead->VSTR;
		v.s = kd.o.boxed;
		kd = v;
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_LIST){
		if(v.o.takind != 0)
			tasync(v.o);
		i := -1;
		if(kd.tag == JsRead->VINT)
			i = kd.b;
		else if(kd.tag == JsRead->VREAL)
			i = int kd.r;
		else if(kd.tag == JsRead->VSTR)
			i = arrayname(kd.s);
		if(i >= 0 && v.o.nprop == 0){
			if(i < v.o.nelem){
				if(v.o.takind != 0)
					return taelem(v.o, i);
				return v.o.elems[i];
			}
			if(v.o.proto != nil && v.o.frozen == 0)
				return mkundef();
		}
		if(i >= 0){
			if(hasplain(v.o, holekey(i))){
				if(v.o.proto != nil)
					return getprop(mkobj(v.o.proto),
						strval(kd));
				if(arrproto != nil)
					return getprop(mkobj(arrproto),
						strval(kd));
				return mkundef();
			}
			ek := elemkey(i);
			if(hasplain(v.o, ek)){
				ev := getplain(v.o, ek);
				if(ev.tag == JsRead->VOBJ &&
				   ev.o.nkind == OK_ACCESSOR){
					if(ev.o.gfn.tag == JsRead->VFUNC ||
					   ev.o.gfn.tag == VNATIVE)
						return callv(curg, currr, ev.o.gfn,
							v, nil);
					return mkundef();
				}
				return ev;
			}
			if(i < v.o.nelem)
				return v.o.elems[i];
			if(v.o.proto != nil)
				return getprop(mkobj(v.o.proto), strval(kd));
			if(arrproto != nil)
				return getprop(mkobj(arrproto), strval(kd));
			return mkundef();
		}
		return getprop(v, strval(kd));
	}
	if(v.tag == JsRead->VSTR){
		i := -1;
		if(kd.tag == JsRead->VINT)
			i = kd.b;
		else if(kd.tag == JsRead->VSTR)
			i = arrayname(kd.s);
		if(i >= 0 && i < len v.s)
			return mkstr(v.s[i:i+1]);
		return getprop(v, strval(kd));
	}
	if(v.tag == JsRead->VOBJ || v.tag == JsRead->VFUNC ||
	   v.tag == VNATIVE || v.tag == JsRead->VBOOL ||
	   v.tag == JsRead->VINT || v.tag == JsRead->VREAL ||
	   v.tag == JsRead->VBIG)
		return getprop(v, strval(kd));
	return mkundef();
}

setindex(v: JsRead->V, key: JsRead->V, val: JsRead->V)
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_PROXY){
		setprop(v, propekey(key), val);
		return;
	}
	if(v.tag == JsRead->VFUNC || v.tag == VNATIVE){
		setprop(v, propekey(key), val);
		return;
	}
	if(v.tag != JsRead->VOBJ){
		if(curstrict != 0)
			typethrow("cannot set property on a primitive value");
		return;
	}
	kk := key;
	if(kk.tag == JsRead->VOBJ && kk.o.nkind == OK_SYMBOL){
		sv: JsRead->V;
		sv.tag = JsRead->VSTR;
		sv.s = kk.o.boxed;
		kk = sv;
	}
	key = kk;
	o := v.o;
	if(o.nkind == OK_LIST){
		if(o.takind != 0)
			tasync(o);
		i := -1;
		if(key.tag == JsRead->VINT)
			i = key.b;
		else if(key.tag == JsRead->VREAL)
			i = int key.r;
		else if(key.tag == JsRead->VSTR)
			i = arrayname(key.s);
		if(i >= 0 && i < 1000000 && o.nprop == 0 &&
		   o.frozen == 0){
			if(o.takind != 0){
				if(i >= o.nelem || tasetok(o, i) == 0)
					return;
				val = tacoerce(o.takind, val);
				o.elems[i] = val;
				bb := tahasbuf(o);
				if(bb != nil)
					taenc1(bb, o.off +
						i * tabytes(o.takind),
						o.takind, val);
				return;
			}
			ensure_len(o, i + 1);
			o.elems[i] = val;
			if(o.takind != 0){
				bb := tahasbuf(o);
				if(bb != nil)
					taenc1(bb, o.off +
						i * tabytes(o.takind),
						o.takind, val);
			}
			return;
		}
		if(i >= 0 && i < 1000000){
			ek := elemkey(i);
			if(hasplain(o, ek)){
				ev := getplain(o, ek);
				if(ev.tag == JsRead->VOBJ &&
				   ev.o.nkind == OK_ACCESSOR){
					if(ev.o.sfn.tag == JsRead->VFUNC ||
					   ev.o.sfn.tag == VNATIVE)
						callv(curg, currr, ev.o.sfn, v,
							array[1] of {* => val});
					return;
				}
				if((pfget(o, ek) & P_NONWRITE) != 0)
					return;
				setplain(o, ek, val);
			}
			if(i >= o.nelem && o.frozen != 0){
				if(curstrict != 0)
					typethrow("object is not extensible");
				return;
			}
			if(o.takind != 0)
				val = tacoerce(o.takind, val);
			ensure_len(o, i + 1);
			o.elems[i] = val;
			delprop(mkobj(o), mkstr(holekey(i)));
			return;
		}
	}
	setprop(v, strval(key), val);
}

# dense array element access for the interpreter hot path.
# Returns -1 when the receiver is not a plain dense array, so the generic
# path handles the case.
# resolved name for a constant-pool atom, cached per atom id
resolveatom(rr: ref JsRead->R, a: int): string
{
	if(a >= 0 && a < GCMAX){
		if(atomcache[a] != nil && atomowner[a] == rr)
			return atomcache[a];
		s := jsread->resolve(rr, a);
		atomcache[a] = s;
		atomowner[a] = rr;
		return s;
	}
	return jsread->resolve(rr, a);
}

fastget(ov: JsRead->V, key: JsRead->V): (int, JsRead->V)
{
	if(ov.tag != JsRead->VOBJ)
		return (-1, mkundef());
	o := ov.o;
	if(o.nkind != OK_LIST || o.nprop != 0)
		return (-1, mkundef());
	if(o.takind != 0)
		tasync(o);
	i := -1;
	if(key.tag == JsRead->VINT)
		i = key.b;
	else if(key.tag == JsRead->VREAL)
		i = int key.r;
	else if(key.tag == JsRead->VSTR)
		i = arrayname(key.s);
	if(i < 0 || i >= o.nelem)
		return (-1, mkundef());
	if(o.takind != 0)
		return (0, taelem(o, i));
	return (0, o.elems[i]);
}

faststore(ov: JsRead->V, key: JsRead->V, val: JsRead->V): int
{
	if(ov.tag != JsRead->VOBJ)
		return -1;
	o := ov.o;
	if(o.nkind != OK_LIST || o.nprop != 0)
		return -1;
	if(o.takind != 0)
		tasync(o);
	i := -1;
	if(key.tag == JsRead->VINT)
		i = key.b;
	else if(key.tag == JsRead->VREAL)
		i = int key.r;
	else if(key.tag == JsRead->VSTR)
		i = arrayname(key.s);
	if(i < 0 || i >= 1000000)
		return -1;
	if(o.frozen != 0 && i >= o.nelem)
		return -1;
	nv := val;
	if(o.takind != 0){
		if(i >= o.nelem || tasetok(o, i) == 0)
			return 0;
		nv = tacoerce(o.takind, val);
		o.elems[i] = nv;
		bb := tahasbuf(o);
		if(bb != nil)
			taenc1(bb, o.off + i * tabytes(o.takind),
				o.takind, nv);
		return 0;
	}
	ensure_len(o, i + 1);
	o.elems[i] = nv;
	if(o.takind != 0){
		bb := tahasbuf(o);
		if(bb != nil)
			taenc1(bb, o.off + i * tabytes(o.takind),
				o.takind, nv);
	}
	return 0;
}

indexof(s: string, sub: string): int
{
	if(sub == "")
		return 0;
	for(i := 0; i + len sub <= len s; i++)
		if(s[i:i+len sub] == sub)
			return i;
	return -1;
}

p2r(n: int): real
{
	r := 1.0;
	if(n >= 0){
		for(k := 0; k < n; k++)
			r = r * 2.0;
	}else{
		for(k := 0; k < -n; k++)
			r = r / 2.0;
	}
	return r;
}

f16dec(u: int): real
{
	neg := (u & 16r8000) != 0;
	e := (u >> 10) & 31;
	m := u & 1023;
	v: real;
	if(e == 0)
		v = real m / 1024.0 * p2r(-14);
	else if(e == 31)
		v = infval() - infval();
	else
		v = (1.0 + real m / 1024.0) * p2r(e - 15);
	if(neg)
		v = -v;
	return v;
}

f16enc(x: real): int
{
	if(isnanx(x))
		return 16r7E00;
	sign := 0;
	if(x < 0.0 || (x == 0.0 && 1.0 / x < 0.0)){
		sign = 16r8000;
		x = -x;
	}
	if(isinfx(x))
		return sign | 16r7C00;
	if(x == 0.0)
		return sign;
	e := 0;
	while(x >= 2.0 && e < 16){
		x = x / 2.0;
		e++;
	}
	while(x < 1.0 && e > -24){
		x = x * 2.0;
		e--;
	}
	if(e < -14){
		mf := x * p2r(e + 24) * 1024.0;
		m := int mf;
		if(real m > mf)
			m--;
		if(mf - real m >= 0.5)
			m++;
		if(m > 1023)
			m = 1023;
		return sign | m;
	}
	frac := x - 1.0;
	mf2 := frac * 1024.0;
	m := int mf2;
	if(real m > mf2)
		m--;
	if(mf2 - real m >= 0.5)
		m++;
	if(m >= 1024){
		m = 0;
		e++;
	}
	if(e > 15)
		return sign | 16r7C00;
	return sign | ((e + 15) << 10) | m;
}

b64chars(url: int): string
{
	if(url)
		return "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
	return "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
}

b64val(c: int, url: int): int
{
	if(c >= 'A' && c <= 'Z') return c - 'A';
	if(c >= 'a' && c <= 'z') return c - 'a' + 26;
	if(c >= '0' && c <= '9') return c - '0' + 52;
	if(url && c == '-') return 62;
	if(url && c == '_') return 63;
	if(!url && c == '+') return 62;
	if(!url && c == '/') return 63;
	return -1;
}

# decode base64; returns (bytes, read)
b64decode(s: string, url: int, chunk: string): (array of int, int)
{
	out := array[len s] of int;
	n := 0;
	i := 0;
	ended := 0;
	while(i < len s){
		if(ended)
			errthrow(E_SYNTAX, "invalid base64");
		if(i + 4 <= len s){
			c0 := int s[i];
			c1 := int s[i+1];
			c2 := int s[i+2];
			c3 := int s[i+3];
			if(c2 == '=' || c3 == '='){
				if(c2 == '=' && c3 != '=')
					errthrow(E_SYNTAX, "invalid base64");
				v0 := b64val(c0, url);
				v1 := b64val(c1, url);
				if(v0 < 0 || v1 < 0)
					errthrow(E_SYNTAX, "invalid base64");
				out[n] = v0 * 4 + (v1 >> 4);
				n++;
				if(c2 != '='){
					v2 := b64val(c2, url);
					if(v2 < 0)
						errthrow(E_SYNTAX, "invalid base64");
					if((v1 & 15) != 0 && chunk == "strict")
						errthrow(E_SYNTAX, "invalid base64");
					out[n] = ((v1 & 15) << 4) | (v2 >> 2);
					n++;
				}
				if(i + 4 != len s)
					errthrow(E_SYNTAX, "invalid base64");
				return (out[0:n], i + 4);
			}
			v0 := b64val(c0, url);
			v1 := b64val(c1, url);
			v2 := b64val(c2, url);
			v3 := b64val(c3, url);
			if(v0 < 0 || v1 < 0 || v2 < 0 || v3 < 0)
				errthrow(E_SYNTAX, "invalid base64");
			out[n] = v0 * 4 + (v1 >> 4);
			out[n+1] = ((v1 & 15) << 4) | (v2 >> 2);
			out[n+2] = ((v2 & 3) << 6) | v3;
			n += 3;
			i += 4;
			continue;
		}
		# tail
		tl9 := len s - i;
		if(chunk == "stop-before-partial")
			return (out[0:n], i);
		if(tl9 == 1)
			errthrow(E_SYNTAX, "invalid base64");
		v0 := b64val(int s[i], url);
		v1 := b64val(int s[i+1], url);
		if(v0 < 0 || v1 < 0)
			errthrow(E_SYNTAX, "invalid base64");
		out[n] = v0 * 4 + (v1 >> 4);
		n++;
		if(tl9 == 3){
			v2 := b64val(int s[i+2], url);
			if(v2 < 0)
				errthrow(E_SYNTAX, "invalid base64");
			if((v1 & 15) != 0 && chunk == "strict")
				errthrow(E_SYNTAX, "invalid base64");
			out[n] = ((v1 & 15) << 4) | (v2 >> 2);
			n++;
			if((v2 & 3) != 0 && chunk == "strict")
				errthrow(E_SYNTAX, "invalid base64");
		}else if((v1 & 15) != 0 && chunk == "strict")
			errthrow(E_SYNTAX, "invalid base64");
		return (out[0:n], len s);
	}
	return (out[0:n], i);
}

# BigInt in the given radix (2..36)
bigtostr(n: big, radix: int): string
{
	digits := "0123456789abcdefghijklmnopqrstuvwxyz";
	if(n == big 0)
		return "0";
	neg := 0;
	m := n;
	if(m < big 0){
		neg = 1;
		m = -m;
	}
	out := "";
	while(m > big 0){
		d := int (m % big radix);
		out = digits[d:d+1] + out;
		m = m / big radix;
	}
	if(neg)
		out = "-" + out;
	return out;
}

# integer in the given radix (2..36)
inttostr(n: int, radix: int): string
{
	digits := "0123456789abcdefghijklmnopqrstuvwxyz";
	if(n == 0)
		return "0";
	neg := 0;
	m := n;
	if(m < 0){
		neg = 1;
		m = -m;
	}
	out := "";
	while(m > 0){
		d := m % radix;
		out = digits[d:d+1] + out;
		m = m / radix;
	}
	if(neg)
		out = "-" + out;
	return out;
}

# ToIndex: Infinity -> RangeError, BigInt -> TypeError, NaN -> 0
# truncate a real toward zero (Limbo's int conversion rounds)
truncr(x: real): int
{
	n := int x;
	if(x >= 0.0){
		if(real n > x)
			n--;
	}else{
		if(real n < x)
			n++;
	}
	return n;
}

toindex(v: JsRead->V, def: int): int
{
	if(v.tag == JsRead->VUNDEF)
		return def;
	p := toprim(curg, currr, v, "number");
	if(p.tag == JsRead->VBIG)
		typethrow("Cannot convert a BigInt to a number");
	x := numval(p);
	if(isinfx(x))
		errthrow(E_RANGE, "index out of range");
	if(isnanx(x))
		return 0;
	return truncr(x);
}

# ToString that rejects Symbols (string method arguments)
symstr(v: JsRead->V): string
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("Cannot convert a Symbol to a string");
	if(v.tag == JsRead->VOBJ || v.tag == JsRead->VFUNC)
		return strval(toprim(curg, currr, v, "string"));
	return strval(v);
}

# ToIntegerOrInfinity, invoking valueOf/toString; the default is only for
# undefined (absent argument)
tointarg(v: JsRead->V, def: int): int
{
	if(v.tag == JsRead->VUNDEF)
		return def;
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("Cannot convert a Symbol to a number");
	x := numval(toprim(curg, currr, v, "number"));
	if(isnanx(x))
		return 0;
	if(isinfx(x)){
		if(x > 0.0)
			return 2147483647;
		return -2147483647;
	}
	return truncr(x);
}

# decimal form of a real in the range where JS uses plain notation
fmtdec(x: real): string
{
	s := sys->sprint("%.12f", x);
	i := len s;
	while(i > 1 && s[i-1] == '0')
		i--;
	if(i > 1 && s[i-1] == '.')
		i--;
	return s[0:i];
}

stridx(v: JsRead->V, def: int): int
{
	if(v.tag == JsRead->VINT)
		return v.b;
	if(v.tag == JsRead->VREAL && !isnanx(v.r))
		return int v.r;
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("Cannot convert a Symbol to a number");
	return def;
}

strmap(s: string, upper: int): string
{
	b := array[len s] of byte;
	for(i := 0; i < len s; i++){
		c := int s[i];
		if(upper && c >= 'a' && c <= 'z')
			c -= 32;
		else if(!upper && c >= 'A' && c <= 'Z')
			c += 32;
		b[i] = byte c;
	}
	return string b;
}

jsonquote(s: string): string
{
	out := "\"";
	for(i := 0; i < len s; i++){
		c := int s[i];
		case c {
		'"' => out += "\\\"";
		'\\' => out += "\\\\";
		'\n' => out += "\\n";
		'\r' => out += "\\r";
		'\t' => out += "\\t";
		* =>
			if(c < 32 || (c >= 16rD800 && c <= 16rDFFF))
				out += sys->sprint("\\u%04x", c);
			else
				out += sys->sprint("%c", c);
		}
	}
	return out + "\"";
}

# --- JSON.stringify -------------------------------------------------------
js_gap: string;
js_repl: JsRead->V;
js_seen: ref JsRead->Obj;
js_wl: JsRead->V;
js_reviver: JsRead->V;

jsobjseen(o: ref JsRead->Obj): int
{
	if(js_seen == nil)
		return 0;
	for(i := 0; i < js_seen.nelem; i++)
		if(js_seen.elems[i].tag == JsRead->VOBJ &&
		   js_seen.elems[i].o == o)
			return 1;
	return 0;
}

jspushseen(o: ref JsRead->Obj)
{
	if(js_seen == nil)
		js_seen = newlist();
	listpush(js_seen, mkobj(o));
}

jspopseen()
{
	if(js_seen != nil && js_seen.nelem > 0)
		js_seen.nelem--;
}

jsonind(n: int): string
{
	out := "";
	for(i := 0; i < n; i++)
		out += js_gap;
	return out;
}

jsonrevive(holder: JsRead->V, key: string): JsRead->V
{
	val := getprop(holder, key);
	if(val.tag == JsRead->VOBJ){
		if(val.o.nkind == OK_LIST){
			for(i := 0; i < val.o.nelem; i++){
				kn2 := sys->sprint("%d", i);
				nv := jsonrevive(val, kn2);
				if(nv.tag == JsRead->VUNDEF)
					delprop(val, mkstr(kn2));
				else
					setprop(val, kn2, nv);
			}
		}else if(val.o.nkind == OK_PLAIN){
			ks := objkeys(val.o);
			for(i := 0; i < ks.nelem; i++){
				kn2 := strval(ks.elems[i]);
				nv := jsonrevive(val, kn2);
				if(nv.tag == JsRead->VUNDEF)
					delprop(val, mkstr(kn2));
				else
					setprop(val, kn2, nv);
			}
		}
	}
	two := array[2] of JsRead->V;
	two[0] = mkstr(key);
	two[1] = val;
	return callv(curg, currr, js_reviver, holder, two);
}

jsonval(v: JsRead->V, key: string): string
{
	if(v.tag == JsRead->VOBJ && hasplain(v.o, "@@rawjson"))
		return strval(getplain(v.o, "@@rawjson"));
	# toJSON
	if(v.tag == JsRead->VOBJ || v.tag == JsRead->VFUNC){
		tj := getprop(v, "toJSON");
		if(tj.tag == JsRead->VFUNC || tj.tag == VNATIVE ||
		   (tj.tag == JsRead->VOBJ && tj.o.nkind == OK_BOUND)){
			one := array[1] of JsRead->V;
			one[0] = mkstr(key);
			v = callv(curg, currr, tj, v, one);
		}
	}
	if(js_repl.tag == JsRead->VFUNC || js_repl.tag == VNATIVE ||
	   (js_repl.tag == JsRead->VOBJ && js_repl.o.nkind == OK_BOUND)){
		two := array[2] of JsRead->V;
		two[0] = mkstr(key);
		two[1] = v;
		v = callv(curg, currr, js_repl, mkundef(), two);
	}
	case v.tag {
	JsRead->VSTR => return jsonquote(v.s);
	JsRead->VINT => return sys->sprint("%d", v.b);
	JsRead->VREAL =>
		if(isnanx(v.r) || isinfx(v.r))
			return "null";
		return sys->sprint("%g", v.r);
	JsRead->VBOOL =>
		if(v.b)
			return "true";
		return "false";
	JsRead->VBIG =>
		typethrow("Do not know how to serialize a BigInt");
	JsRead->VUNDEF or JsRead->VFUNC or VNATIVE =>
		return "";
	JsRead->VOBJ =>
	}
	o := v.o;
	if(o.nkind == OK_LIST){
		if(jsobjseen(o))
			typethrow("Converting circular structure to JSON");
		jspushseen(o);
		if(o.nelem == 0){
			jspopseen();
			return "[]";
		}
		out := "[";
		pad := jsonind(js_seen.nelem);
		for(i := 0; i < o.nelem; i++){
			vv := mkundef();
			if(!hasplain(o, holekey(i))){
				ek := elemkey(i);
				if(hasplain(o, ek)){
					vv = getplain(o, ek);
					if(vv.tag == JsRead->VOBJ &&
					   vv.o.nkind == OK_ACCESSOR){
						if(vv.o.gfn.tag == JsRead->VFUNC ||
						   vv.o.gfn.tag == VNATIVE)
							vv = callv(curg, currr,
								vv.o.gfn, v, nil);
						else
							vv = mkundef();
					}
				}else if(i < o.nelem)
					vv = o.elems[i];
			}
			sv := jsonval(vv,
				sys->sprint("%d", i));
			if(js_gap != "")
				out += "\n" + pad;
			if(sv == "")
				out += "null";
			else
				out += sv;
			if(i + 1 < o.nelem)
				out += ",";
		}
		cind := jsonind(js_seen.nelem - 1);
		jspopseen();
		if(js_gap != "")
			out += "\n" + cind;
		return out + "]";
	}
	if(jsobjseen(o))
		typethrow("Converting circular structure to JSON");
	jspushseen(o);
	ks := objkeys(o);
	if(js_wl.tag == JsRead->VOBJ && js_wl.o.nkind == OK_LIST){
		filt := newlist();
		for(wi := 0; wi < js_wl.o.nelem; wi++){
			kn := propekey(js_wl.o.elems[wi]);
			dup := 0;
			for(fi := 0; fi < filt.nelem; fi++)
				if(strval(filt.elems[fi]) == kn)
					dup = 1;
			if(!dup)
				listpush(filt, mkstr(kn));
		}
		ks = filt;
	}
	out := "{";
	pad := jsonind(js_seen.nelem);
	n := 0;
	for(i := 0; i < ks.nelem; i++){
		kn := strval(ks.elems[i]);
		vv := getprop(v, kn);
		sv := jsonval(vv, kn);
		if(sv == "")
			continue;
		if(n > 0)
			out += ",";
		if(js_gap != "")
			out += "\n" + pad;
		out += jsonquote(kn) + ":";
		if(js_gap != "")
			out += " ";
		out += sv;
		n++;
	}
	cind2 := jsonind(js_seen.nelem - 1);
	jspopseen();
	if(js_gap != "")
		out += "\n" + cind2;
	return out + "}";
}

jsonstr(v: JsRead->V): string
{
	oldgap := js_gap;
	oldrepl := js_repl;
	js_gap = "";
	js_repl = mkundef();
	r := jsonval(v, "");
	js_gap = oldgap;
	js_repl = oldrepl;
	return r;
}

J: adt {
	s:	string;
	i:	int;
	ok:	int;
};

jskip(j: ref J)
{
	while(j.i < len j.s){
		c := j.s[j.i];
		if(c != ' ' && c != '\t' && c != '\n' && c != '\r')
			break;
		j.i++;
	}
}

jstr(j: ref J): string
{
	out := "";
	if(j.i >= len j.s || j.s[j.i] != '"'){
		j.ok = 0;
		return "";
	}
	j.i++;
	while(j.i < len j.s){
		c := int j.s[j.i];
		if(c == '"'){
			j.i++;
			return out;
		}
		if(c < 32){
			j.ok = 0;
			return out;
		}
		if(c == '\\'){
			j.i++;
			if(j.i >= len j.s)
				break;
			e := int j.s[j.i];
			case e {
			'"' => out += "\"";
			'\\' => out += "\\";
			'/' => out += "/";
			'b' => out += sys->sprint("%c", 8);
			'f' => out += sys->sprint("%c", 12);
			'n' => out += "\n";
			'r' => out += "\r";
			't' => out += "\t";
			'u' =>
				if(j.i + 4 >= len j.s){
					j.ok = 0;
					return out;
				}
				n := 0;
				for(k := 1; k <= 4; k++){
					d := int j.s[j.i+k];
					if(d >= '0' && d <= '9')
						n = n * 16 + d - '0';
					else if(d >= 'a' && d <= 'f')
						n = n * 16 + d - 'a' + 10;
					else if(d >= 'A' && d <= 'F')
						n = n * 16 + d - 'A' + 10;
					else{
						j.ok = 0;
						return out;
					}
				}
				j.i += 4;
				out += sys->sprint("%c", n);
			* =>
				j.ok = 0;
				return out;
			}
			j.i++;
			continue;
		}
		out += sys->sprint("%c", c);
		j.i++;
	}
	j.ok = 0;
	return out;
}

jarray(j: ref J): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_LIST;
	items: list of JsRead->V;
	n := 0;
	j.i++;
	jskip(j);
	if(j.i < len j.s && j.s[j.i] == ']'){
		j.i++;
		return mkobj(o);
	}
	for(;;){
		v := jvalue(j);
		if(!j.ok)
			return mkundef();
		items = v :: items;
		n++;
		jskip(j);
		if(j.i < len j.s && j.s[j.i] == ','){
			j.i++;
			continue;
		}
		if(j.i < len j.s && j.s[j.i] == ']'){
			j.i++;
			break;
		}
		j.ok = 0;
		return mkundef();
	}
	o.elems = array[n] of JsRead->V;
	for(i := n - 1; i >= 0; i--){
		o.elems[i] = hd items;
		items = tl items;
	}
	o.nelem = n;
	return mkobj(o);
}

jobject(j: ref J): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_PLAIN;
	j.i++;
	jskip(j);
	if(j.i < len j.s && j.s[j.i] == '}'){
		j.i++;
		return mkobj(o);
	}
	for(;;){
		jskip(j);
		k := jstr(j);
		if(!j.ok)
			return mkundef();
		jskip(j);
		if(j.i >= len j.s || j.s[j.i] != ':'){
			j.ok = 0;
			return mkundef();
		}
		j.i++;
		v := jvalue(j);
		if(!j.ok)
			return mkundef();
		setplain(o, k, v);
		jskip(j);
		if(j.i < len j.s && j.s[j.i] == ','){
			j.i++;
			continue;
		}
		if(j.i < len j.s && j.s[j.i] == '}'){
			j.i++;
			break;
		}
		j.ok = 0;
		return mkundef();
	}
	return mkobj(o);
}

mkreal2(s: string): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VREAL;
	v.r = real s;
	return v;
}

jnumber(j: ref J): JsRead->V
{
	start := j.i;
	isreal := 0;
	if(j.i < len j.s && j.s[j.i] == '-')
		j.i++;
	if(j.i >= len j.s || j.s[j.i] < '0' || j.s[j.i] > '9'){
		j.ok = 0;
		return mkundef();
	}
	if(j.s[j.i] == '0')
		j.i++;
	else
		while(j.i < len j.s && j.s[j.i] >= '0' && j.s[j.i] <= '9')
			j.i++;
	if(j.i < len j.s && j.s[j.i] == '.'){
		isreal = 1;
		j.i++;
		if(j.i >= len j.s || j.s[j.i] < '0' || j.s[j.i] > '9'){
			j.ok = 0;
			return mkundef();
		}
		while(j.i < len j.s && j.s[j.i] >= '0' && j.s[j.i] <= '9')
			j.i++;
	}
	if(j.i < len j.s && (j.s[j.i] == 'e' || j.s[j.i] == 'E')){
		isreal = 1;
		j.i++;
		if(j.i < len j.s && (j.s[j.i] == '+' || j.s[j.i] == '-'))
			j.i++;
		if(j.i >= len j.s || j.s[j.i] < '0' || j.s[j.i] > '9'){
			j.ok = 0;
			return mkundef();
		}
		while(j.i < len j.s && j.s[j.i] >= '0' && j.s[j.i] <= '9')
			j.i++;
	}
	t := j.s[start:j.i];
	if(t == "-0")
		return mkreal(-0.0);
	if(isreal)
		return mkreal2(t);
	return mkint2(t);
}

jvalue(j: ref J): JsRead->V
{
	jskip(j);
	if(j.i >= len j.s){
		j.ok = 0;
		return mkundef();
	}
	c := j.s[j.i];
	if(c == '{')
		return jobject(j);
	if(c == '[')
		return jarray(j);
	if(c == '"')
		return mkstr(jstr(j));
	if(j.i + 4 <= len j.s && j.s[j.i:j.i+4] == "true"){
		j.i += 4;
		return mkbool(1);
	}
	if(j.i + 5 <= len j.s && j.s[j.i:j.i+5] == "false"){
		j.i += 5;
		return mkbool(0);
	}
	if(j.i + 4 <= len j.s && j.s[j.i:j.i+4] == "null"){
		j.i += 4;
		v: JsRead->V;
		v.tag = JsRead->VNULL;
		return v;
	}
	return jnumber(j);
}

mathv(v: JsRead->V): real
{
	if(v.tag == JsRead->VINT)
		return real v.b;
	if(v.tag == JsRead->VREAL)
		return v.r;
	return 0.0;
}

applycb(g: ref G, rr: ref JsRead->R, cb: JsRead->V)
{
	if(trace)
		sys->print("applycb tag=%d\n", cb.tag);
	if(cb.tag == JsRead->VFUNC)
		callv(g, rr, cb, mkundef(), nil);
}

callv(g: ref G, rr: ref JsRead->R, fv: JsRead->V, recv: JsRead->V, argv: array of JsRead->V): JsRead->V
{
	if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_PROXY){
		tr := proxytrap(fv, "apply");
		if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
			args := newlist();
			if(argv != nil)
				for(i := 0; i < len argv; i++)
					listpush(args, argv[i]);
			three := array[3] of JsRead->V;
			three[0] = fv.o.pval;
			three[1] = recv;
			three[2] = mkobj(args);
			return callv(g, rr, tr, fv.o.gfn, three);
		}
		return callv(g, rr, fv.o.pval, recv, argv);
	}
	if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_BOUND){
		if(fv.o.tstr == "localeget"){
			if(recv.tag != JsRead->VOBJ ||
			   recv.o.nkind != OK_PLAIN ||
			   recv.o.cls != IN_LOCALE)
				typethrow("not a Locale");
			return intlgetprop(recv, fv.o.boxed[4:]);
		}
		if(fv.o.tstr == "taguard"){
			if(recv.tag != JsRead->VOBJ ||
			   recv.o.nkind != OK_LIST || recv.o.takind == 0)
				typethrow("this is not a typed array");
			if(recv.o.pval.tag == JsRead->VOBJ &&
			   recv.o.pval.o.nkind == OK_ABUF &&
			   recv.o.pval.o.tstr == "detached")
				typethrow("ArrayBuffer is detached");
			return native(fv.o.off, g, rr, recv, argv);
		}
		nb := fv.o.nelem;
		na := nb;
		if(argv != nil)
			na += len argv;
		args := array[na] of JsRead->V;
		for(i := 0; i < nb; i++)
			args[i] = fv.o.elems[i];
		if(argv != nil)
			for(i = 0; i < len argv; i++)
				args[nb + i] = argv[i];
		return callv(g, rr, fv.o.pval, fv.o.gfn, args);
	}
	if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_ASYNC){
		av := mkundef();
		if(argv != nil && len argv >= 1)
			av = argv[0];
		if(fv.o.refkind == 4){
			resolvep(fv.o.pval, av);
			return mkundef();
		}
		if(fv.o.refkind == 5){
			rejectp(fv.o.pval, av);
			return mkundef();
		}
		async_resume(g, rr, fv.o.off, av, fv.o.refkind, fv.o.pval);
		return mkundef();
	}
	if(fv.tag == VNATIVE)
		return native(fv.b, g, rr, recv, argv);
	if(fv.tag == JsRead->VFUNC)
		return run(g, rr, fv.f, argv, recv, fv.env);
	# calling a non-function is a catchable TypeError, not a VM abort
	typethrow(lastfield + " is not a function");
	return mkundef();
}

# ---------- Temporal helpers ----------

tdrfloor(x: real): int
{
	n := int x;
	if(real n > x)
		n--;
	return n;
}

tdtrunc(x: real): int
{
	n := int x;
	if(x >= 0.0 && real n > x)
		n--;
	if(x < 0.0 && real n < x)
		n++;
	return n;
}

tdint(v: JsRead->V): int
{
	if(v.tag == JsRead->VUNDEF || v.tag == JsRead->VNULL)
		return 0;
	if(v.tag == JsRead->VBIG)
		typethrow("cannot convert a BigInt to a number");
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("Cannot convert a Symbol to a number");
	x := numval(toprim(curg, currr, v, "number"));
	if(isnanx(x) || isinfx(x))
		errthrow(E_RANGE, "invalid number");
	return tdtrunc(x);
}

tdintstrict(v: JsRead->V): int
{
	if(v.tag == JsRead->VUNDEF)
		return 0;
	if(v.tag == JsRead->VBIG)
		typethrow("cannot convert a BigInt to a number");
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("cannot convert a Symbol to a number");
	z := numval(toprim(curg, currr, v, "number"));
	if(isnanx(z) || isinfx(z))
		errthrow(E_RANGE, "invalid duration field");
	if(z >= 2147483647.0 || z <= -2147483648.0)
		errthrow(E_RANGE, "duration field out of range");
	if(z != real tdtrunc(z))
		errthrow(E_RANGE, "non-integer duration field");
	return tdtrunc(z);
}

tdpad(n: int, w: int): string
{
	digits := sys->sprint("%d", n);
	if(n < 0)
		digits = sys->sprint("%d", -n);
	out := digits;
	while(len out < w)
		out = "0" + out;
	if(n < 0)
		out = "-" + out;
	return out;
}

tdyearstr(y: int): string
{
	if(y >= 0 && y <= 9999)
		return tdpad(y, 4);
	if(y < 0)
		return "-" + tdpad(-y, 6);
	return "+" + tdpad(y, 6);
}

tdfmtdate(y: int, mo: int, d: int): string
{
	return tdyearstr(y) + "-" + tdpad(mo, 2) + "-" + tdpad(d, 2);
}

tdfmttime(h: int, mi: int, s: int, ms: int, us: int, ns: int): string
{
	out := tdpad(h, 2) + ":" + tdpad(mi, 2) + ":" + tdpad(s, 2);
	if(ms != 0 || us != 0 || ns != 0){
		frac := tdpad(ms, 3) + tdpad(us, 3) + tdpad(ns, 3);
		while(len frac > 0 && frac[len frac - 1] == '0')
			frac = frac[0:len frac - 1];
		out += "." + frac;
	}
	return out;
}

tdfmttime2(h: int, mi: int, s: int, ms: int, us: int, ns: int,
           fdigits: int, hasf: int): string
{
	if(fdigits == -2)
		return tdpad(h, 2) + ":" + tdpad(mi, 2);
	out := tdpad(h, 2) + ":" + tdpad(mi, 2) + ":" + tdpad(s, 2);
	if(!hasf)
		return tdfmttime(h, mi, s, ms, us, ns);
	if(fdigits <= 0)
		return out;
	if(fdigits > 9)
		fdigits = 9;
	frac := tdpad(ms, 3) + tdpad(us, 3) + tdpad(ns, 3);
	return out + "." + frac[0:fdigits];
}

tdtimestr2(o: ref JsRead->Obj, fdigits: int, hasf: int): string
{
	return tdfmttime2(o.th, o.tmi, o.ts, o.tms, o.tus, o.tns, fdigits, hasf);
}

tdtimedate2(o: ref JsRead->Obj, fdigits: int, hasf: int): string
{
	return tdfmtdate(o.ty, o.tm, o.td) + "T" + tdtimestr2(o, fdigits, hasf);
}

tddim(y: int, mo: int): int
{
	if(mo == 12)
		return daysfrom(y + 1, 1, 1) - daysfrom(y, 12, 1);
	return daysfrom(y, mo + 1, 1) - daysfrom(y, mo, 1);
}

tdvalid(y: int, mo: int, d: int): int
{
	if(mo < 1 || mo > 12 || d < 1)
		return 0;
	if(y < -271821 || y > 275760)
		return 0;
	return d <= tddim(y, mo);
}

tdvalidiso(y: int, mo: int, d: int): int
{
	if(!tdvalid(y, mo, d))
		return 0;
	dd := daysfrom(y, mo, d);
	if(dd < daysfrom(-271821, 4, 19) || dd > daysfrom(275760, 9, 13))
		return 0;
	return 1;
}

tdvalidym(y: int, mo: int): int
{
	idx := y * 12 + (mo - 1);
	lo := -271821 * 12 + 3;
	hi := 275760 * 12 + 8;
	if(idx < lo || idx > hi)
		return 0;
	return 1;
}

tdvalidpdt(y: int, mo: int, d: int, h: int, mi: int, se: int,
           ms: int, us: int, ns: int): int
{
	if(!tdvalid(y, mo, d))
		return 0;
	dd := daysfrom(y, mo, d);
	lo := daysfrom(-271821, 4, 19);
	hi := daysfrom(275760, 9, 13);
	if(dd < lo || dd > hi)
		return 0;
	if(dd == lo && (h | mi | se | ms | us | ns) == 0)
		return 0;
	return 1;
}

tdnew(c: int): ref JsRead->Obj
{
	o := ref JsRead->Obj;
	o.nkind = OK_PLAIN;
	o.cls = c;
	o.tstr = "iso8601";
	o.boxed = "iso8601";
	if(c >= 0 && c < len tdpro)
		o.proto = tdpro[c];
	return o;
}

tdis(v: JsRead->V, c: int): int
{
	return v.tag == JsRead->VOBJ && v.o.nkind == OK_PLAIN && v.o.cls == c;
}

tdnum(s: string, at: int, n: int): (int, int)
{
	i := at;
	v := 0;
	k := 0;
	while(k < n && i < len s && s[i] >= '0' && s[i] <= '9'){
		v = v * 10 + int s[i] - '0';
		i++;
		k++;
	}
	return (v, k);
}

tdlower(s: string): string
{
	out := "";
	for(i := 0; i < len s; i++){
		c := s[i];
		if(c >= 'A' && c <= 'Z')
			out += sys->sprint("%c", int c - 'A' + 'a');
		else
			out += s[i:i+1];
	}
	return out;
}

tdupper(s: string): string
{
	out := "";
	for(i := 0; i < len s; i++){
		c := s[i];
		if(c >= 'a' && c <= 'z')
			out += sys->sprint("%c", int c - 'a' + 'A');
		else
			out += s[i:i+1];
	}
	return out;
}

tzlinks()
{
	if(tzlloaded != 0)
		return;
	tzlloaded = 1;
	fd := sys->open("/lib/tzdata.links", Sys->OREAD);
	if(fd == nil)
		return;
	buf := array[65536] of byte;
	n := sys->read(fd, buf, len buf);
	if(n <= 0)
		return;
	txt := string buf[0:n];
	lines: list of string;
	for(i := 0; i < len txt; ){
		j := i;
		while(j < len txt && txt[j] != '\n')
			j++;
		if(j > i)
			lines = txt[i:j] :: lines;
		i = j + 1;
	}
	a := array[len lines] of string;
	b := array[len lines] of string;
	cnt := 0;
	rev2: list of string;
	for(lr := lines; lr != nil; lr = tl lr)
		rev2 = hd lr :: rev2;
	for(ll := rev2; ll != nil; ll = tl ll){
		ln := hd ll;
		sp := 0;
		for(k := 0; k < len ln; k++)
			if(ln[k] == ' '){ sp = k; break; }
		if(sp == 0)
			continue;
		a[cnt] = ln[0:sp];
		b[cnt] = ln[sp+1:];
		cnt++;
	}
	tzlalias = a;
	tzlprim = b;
	tzln = cnt;
}

# primary identifier used for TimeZoneEquals (aliases resolve to their target)
tzprimary(z: string): string
{
	tzlinks();
	l := tdlower(z);
	if(l == "utc" || l == "z" || l == "gmt" || l == "universal" ||
	   l == "zulu" || l == "etc/utc" || l == "etc/gmt" ||
	   l == "etc/universal" || l == "etc/zulu")
		return "UTC";
	i := tzfind(z);
	nm := z;
	if(i >= 0)
		nm = tzfnames[i];
	for(h := 0; h < 6; h++){
		lo2 := 0;
		hi2 := tzln - 1;
		found2 := -1;
		while(lo2 <= hi2){
			mid2 := (lo2 + hi2) / 2;
			c2 := tzcmp(tzlalias[mid2], nm);
			if(c2 == 0){
				found2 = mid2;
				break;
			}
			if(c2 < 0)
				lo2 = mid2 + 1;
			else
				hi2 = mid2 - 1;
		}
		if(found2 < 0)
			break;
		nm = tzlprim[found2];
	}
	if(nm == "Etc/UTC" || nm == "Etc/GMT" || nm == "GMT")
		return "UTC";
	return nm;
}

tzlt(a: string, b: string): int
{
	for(i := 0; i < len a && i < len b; i++){
		if(int a[i] < int b[i])
			return 1;
		if(int a[i] > int b[i])
			return 0;
	}
	return len a < len b;
}

# sorted list of canonical time zone identifiers (Intl.supportedValuesOf)
tzzonelist(): ref JsRead->Obj
{
	no := newlist();
	if(!tzfload())
		return no;
	tzlinks();
	for(i := 0; i < tzfn; i++){
		p := tzprimary(tzfnames[i]);
		found := 0;
		for(j := 0; j < no.nelem; j++)
			if(strval(no.elems[j]) == p){
				found = 1;
				break;
			}
		if(found != 0)
			continue;
		listpush(no, mkstr(p));
	}
	for(si := 1; si < no.nelem; si++){
		v := no.elems[si];
		sj := si - 1;
		while(sj >= 0 && tzlt(v.s, strval(no.elems[sj])) != 0){
			no.elems[sj+1] = no.elems[sj];
			sj--;
		}
		no.elems[sj+1] = v;
	}
	return no;
}

tzcanon(z: string): string
{
	l := tdlower(z);
	if(l == "utc" || l == "z")
		return "UTC";
	# use the tzdb spelling for known identifiers (case-normalisation)
	i0 := tzfind(z);
	if(i0 >= 0)
		return tzfnames[i0];
	# canonicalize IANA names to title case by segment
	if(tzisname(z) == 0)
		return z;
	out := "";
	up := 1;
	i := 0;
	while(i < len z){
		c := z[i];
		if(c == '/'){
			out += z[i:i+1];
			up = 1;
			i++;
			continue;
		}
		# GMT/UTC prefix inside Etc
		if((c == 'g' || c == 'G') && i + 3 <= len z &&
		   tdlower(z[i:i+3]) == "gmt"){
			out += "GMT";
			i += 3;
			up = 0;
			continue;
		}
		if((c == 'u' || c == 'U') && i + 3 <= len z &&
		   tdlower(z[i:i+3]) == "utc"){
			out += "UTC";
			i += 3;
			up = 0;
			continue;
		}
		if(c == '_' || c == '-' || c == '+'){
			out += z[i:i+1];
			up = 1;
			i++;
			continue;
		}
		cc := tdlower(z[i:i+1]);
		if(up != 0)
			cc = tdupper(z[i:i+1]);
		out += cc;
		up = 0;
		i++;
	}
	return out;
}

tzeq(a: string, b: string): int
{
	if(a == b)
		return 1;
	if(tzcanon(a) == tzcanon(b))
		return 1;
	if(tzprimary(a) == tzprimary(b))
		return 1;
	(fa, oa) := tzfixed(a);
	(fb, ob) := tzfixed(b);
	if(fa != 0 && fb != 0 && oa == ob)
		return 1;
	return 0;
}

tzisname(z: string): int
{
	n := len z;
	if(n < 3)
		return 0;
	slash := 0;
	for(i := 0; i < n; i++){
		c := z[i];
		if(c == '/'){
			if(i == 0 || i == n - 1)
				return 0;
			slash = 1;
			continue;
		}
		if((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
		   (c >= '0' && c <= '9') || c == '_' || c == '+' || c == '-')
			continue;
		return 0;
	}
	return slash;
}

tdchecktz(v: JsRead->V)
{
	if(v.tag == JsRead->VUNDEF)
		return;
	if(v.tag == JsRead->VOBJ){
		if(v.o.cls == TD_ZDT)
			return;
		typethrow("time zone must be a string");
	}
	if(v.tag != JsRead->VSTR)
		typethrow("time zone must be a string");
	tdtzid(v);
}

tfloor(a: int, b: int): int
{
	q := a / b;
	if(a % b != 0 && (a < 0) != (b < 0))
		q = q - 1;
	return q;
}

# Ethiopic (Amete Mihret) calendar arithmetic over Julian day numbers.
ethstart(e: int): int
{
	return 1724221 + 365 * (e - 1) + tfloor(e, 4);
}

ethjdn(e: int, m: int, d: int): int
{
	return ethstart(e) + 30 * (m - 1) + (d - 1);
}

ethfrom(jdn: int): (int, int, int)
{
	e := tfloor(4 * (jdn - 1724221), 1461) + 1;
	for(guard := 0; guard < 8; guard++){
		if(ethstart(e) > jdn)
			e--;
		else if(ethstart(e + 1) <= jdn)
			e++;
		else
			break;
	}
	doy := jdn - ethstart(e);
	return (e, doy / 30 + 1, doy % 30 + 1);
}

# tabular Islamic calendar (civil epoch)
islamicStart(y: int): int
{
	return 1948440 + 354 * (y - 1) + tfloor(11 * y + 3, 30);
}

islamicJdn(y: int, m: int, d: int): int
{
	return islamicStart(y) + tfloor(59 * (m - 1) + 1, 2) + (d - 1);
}

islamicFrom(jdn: int): (int, int, int)
{
	y := tfloor(30 * (jdn - 1948440) + 10646, 10631);
	for(guard := 0; guard < 8; guard++){
		if(islamicStart(y) > jdn)
			y--;
		else if(islamicStart(y + 1) <= jdn)
			y++;
		else
			break;
	}
	m := 1;
	for(guard = 0; guard < 16; guard++){
		if(m < 12 && islamicStart(y) + tfloor(59 * m + 1, 2) <= jdn)
			m++;
		else
			break;
	}
	return (y, m, jdn - islamicStart(y) - tfloor(59 * (m - 1) + 1, 2) + 1);
}

isleapg(y: int): int
{
	if((y % 4 == 0 && y % 100 != 0) || y % 400 == 0)
		return 1;
	return 0;
}

indianstart(sy: int): int
{
	g := sy + 78;
	if(isleapg(g))
		return daysfrom(g, 3, 21);
	return daysfrom(g, 3, 22);
}

indianmonthlen(sy: int, m: int): int
{
	if(m == 1){
		if(isleapg(sy + 78))
			return 31;
		return 30;
	}
	if(m <= 6)
		return 31;
	return 30;
}

indianFrom(jdn: int): (int, int, int)
{
	d := jdn - 2440588;
	sy := 0;
	# estimate from the ISO year
	(iy, im, id) := civilfrom(d);
	sy = iy - 78;
	for(guard := 0; guard < 4; guard++){
		if(indianstart(sy) > d)
			sy--;
		else if(indianstart(sy + 1) <= d)
			sy++;
		else
			break;
	}
	doy := d - indianstart(sy);
	m := 1;
	while(m < 12 && doy >= indianmonthlen(sy, m)){
		doy = doy - indianmonthlen(sy, m);
		m++;
	}
	return (sy, m, doy + 1);
}

indianJdn(sy: int, m: int, d: int): int
{
	doy := 0;
	for(k := 1; k < m; k++)
		doy = doy + indianmonthlen(sy, k);
	return indianstart(sy) + doy + d - 1 + 2440588;
}

# Chinese/Dangi lunisolar calendar: embedded month table 1900..2098.
CHN_Y0: con 1900;
CHN_N: con 199;
DAN_Y0: con 1900;
DAN_N: con 150;
chn_mpy(cal: string, y: int): int
{
	y0 := CHN_Y0; n := CHN_N; ll := chn_leap;
	if(cal == "dangi"){ y0 = DAN_Y0; n = DAN_N; ll = dan_leap; }
	if(y < y0 || y >= y0 + n)
		return 12;
	if(ll[y - y0] != 0)
		return 13;
	return 12;
}
chn_lp(cal: string, y: int): int
{
	y0 := CHN_Y0; n := CHN_N; ll := chn_leap;
	if(cal == "dangi"){ y0 = DAN_Y0; n = DAN_N; ll = dan_leap; }
	if(y < y0 || y >= y0 + n)
		return 0;
	return ll[y - y0];
}
chn_ny(cal: string, y: int): int
{
	y0 := CHN_Y0; n := CHN_N; yr := chn_year;
	if(cal == "dangi"){ y0 = DAN_Y0; n = DAN_N; yr = dan_year; }
	if(y < y0 || y >= y0 + n)
		return 0;
	return yr[y - y0];
}
chn_mlen(cal: string, y: int, i: int): int
{
	y0 := CHN_Y0; n := CHN_N; ln := chn_len;
	if(cal == "dangi"){ y0 = DAN_Y0; n = DAN_N; ln = dan_len; }
	if(y < y0 || y >= y0 + n || i < 1 || i > chn_mpy(cal, y))
		return 0;
	return ln[(y - y0) * 13 + i - 1];
}
chn_mstart(cal: string, y: int, i: int): int
{
	d := chn_ny(cal, y);
	for(k := 1; k < i; k++)
		d += chn_mlen(cal, y, k);
	return d;
}
chn_mcum(cal: string, y: int): int
{
	y0 := CHN_Y0; n := CHN_N;
	if(cal == "dangi"){ y0 = DAN_Y0; n = DAN_N; }
	if(y <= y0)
		return 0;
	yy := y;
	if(yy > y0 + n)
		yy = y0 + n;
	t := 0;
	for(k := y0; k < yy; k++)
		t += chn_mpy(cal, k);
	return t;
}
chn_fromd(cal: string, d: int): (int, int, int)
{
	y0 := CHN_Y0; n := CHN_N;
	if(cal == "dangi"){ y0 = DAN_Y0; n = DAN_N; }
	y := y0 + tdtrunc(real (d - chn_ny(cal, y0)) / 365.2425);
	if(y < y0)
		y = y0;
	if(y > y0 + n - 1)
		y = y0 + n - 1;
	for(g := 0; g < 8; g++){
		if(chn_ny(cal, y) > d)
			y--;
		else if(y + 1 <= y0 + n - 1 && chn_ny(cal, y + 1) <= d)
			y++;
		else
			break;
	}
	m := 1;
	nm := chn_mpy(cal, y);
	while(m < nm && d >= chn_mstart(cal, y, m + 1))
		m++;
	return (y, m, d - chn_mstart(cal, y, m) + 1);
}

# Hebrew calendar arithmetic (Hillel II molad-based), in days since 1970-01-01.
HEB_EPOCH: con -2092590;
hleap(y: int): int
{
	if(((y * 7 + 1) % 19) < 7)
		return 1;
	return 0;
}
hdelay1(y: int): int
{
	months := tfloor(235 * y - 234, 19);
	parts := 12084 + 13753 * months;
	day := months * 29 + tfloor(parts, 25920);
	if((3 * (day + 1)) % 7 < 3)
		day++;
	return day;
}
hnewyear(y: int): int
{
	last := hdelay1(y - 1);
	present := hdelay1(y);
	next := hdelay1(y + 1);
	extra := 0;
	if(next - present == 356)
		extra = 2;
	else if(present - last == 382)
		extra = 1;
	return HEB_EPOCH + present + extra;
}
hyearlen(y: int): int
{
	return hnewyear(y + 1) - hnewyear(y);
}
hmonthlen(y: int, m: int): int
{
	leap := hleap(y);
	yl := hyearlen(y);
	if(m == 1)
		return 30;
	if(m == 2){
		if(yl == 355 || yl == 385)
			return 30;
		return 29;
	}
	if(m == 3){
		if(yl == 353 || yl == 383)
			return 29;
		return 30;
	}
	if(m == 4)
		return 29;
	if(m == 5)
		return 30;
	if(leap != 0){
		if(m == 6)
			return 30;
		if(m == 7)
			return 29;
		if(m == 8)
			return 30;
		if(m == 9)
			return 29;
		if(m == 10)
			return 30;
		if(m == 11)
			return 29;
		if(m == 12)
			return 30;
		return 29;
	}
	if(m == 6)
		return 29;
	if(m == 7)
		return 30;
	if(m == 8)
		return 29;
	if(m == 9)
		return 30;
	if(m == 10)
		return 29;
	if(m == 11)
		return 30;
	return 29;
}
hmonths(y: int): int
{
	if(hleap(y) != 0)
		return 13;
	return 12;
}
hcum(y: int): int
{
	return tfloor(235 * y - 234, 19);
}
tchregof(cal: string, y: int, m: int): (int, int)
{
	if(cal == "hebrew"){
		if(hleap(y) != 0){
			if(m == 6) return (5, 1);
			if(m >= 7) return (m - 1, 0);
		}
		return (m, 0);
	}
	if(cal != "chinese" && cal != "dangi")
		return (m, 0);
	lp := chn_lp(cal, y);
	if(lp != 0){
		if(m == lp + 1) return (lp, 1);
		if(m > lp + 1) return (m - 1, 0);
	}
	return (m, 0);
}
tchnumof(cal: string, y: int, reg: int, isleap: int): int
{
	if(cal == "hebrew"){
		if(hleap(y) != 0){
			if(isleap != 0) return 6;
			if(reg >= 6) return reg + 1;
			return reg;
		}
		if(isleap != 0)
			return 0;
		return reg;
	}
	if(cal != "chinese" && cal != "dangi")
		return reg;
	lp := chn_lp(cal, y);
	if(isleap != 0){
		if(lp != 0 && reg == lp) return lp + 1;
		return 0;
	}
	if(lp != 0 && reg > lp) return reg + 1;
	return reg;
}
tdmissmonth(cal: string, y: int, reg: int): int
{
	if(cal == "hebrew")
		return reg + 1;
	return tchnumof(cal, y, reg, 0);
}

tdcaladdup(cal: string, y: int, m: int, d: int,
           years: int, months: int): (int, int, int)
{
	if(cal == "hebrew" || cal == "chinese" || cal == "dangi"){
		(reg, isl) := tchregof(cal, y, m);
		ny := y + years;
		nm := tchnumof(cal, ny, reg, isl);
		if(nm == 0){
			if(tdreject != 0)
				errthrow(E_RANGE, "leap month does not exist");
			nm = tdmissmonth(cal, ny, reg);
		}
		if(nm < 1)
			nm = 1;
		nd := d;
		dim := tdcaldim(cal, ny, nm);
		if(nd > dim){
			if(tdreject != 0)
				errthrow(E_RANGE, "invalid date");
			nd = dim;
		}
		if(months != 0){
			(ny, nm, nd) = tdcaladdmonths(cal, ny, nm, nd, months);
		}
		return (ny, nm, nd);
	}
	ny := y + years;
	nm := m;
	nd := d;
	mn := tdcalmonthsy(cal, ny);
	if(nm > mn){
		if(tdreject != 0)
			errthrow(E_RANGE, "invalid date");
		nm = mn;
	}
	if(nm < 1)
		nm = 1;
	dim := tdcaldim(cal, ny, nm);
	if(nd > dim){
		if(tdreject != 0)
			errthrow(E_RANGE, "invalid date");
		nd = dim;
	}
	if(months != 0){
		(ny, nm, nd) = tdcaladdmonths(cal, ny, nm, nd, months);
	}
	return (ny, nm, nd);
}

hfromd(d: int): (int, int, int)
{
	y := tdtrunc(real (d - HEB_EPOCH) / 365.2468) + 1;
	for(guard := 0; guard < 8; guard++){
		if(hnewyear(y) > d)
			y--;
		else if(hnewyear(y + 1) <= d)
			y++;
		else
			break;
	}
	doy := d - hnewyear(y);
	m := 1;
	nm := hmonths(y);
	while(m < nm && doy >= hmonthlen(y, m)){
		doy = doy - hmonthlen(y, m);
		m++;
	}
	return (y, m, doy + 1);
}

tdcalreal(cal: string): int
{
	if(cal == "hebrew" || cal == "chinese" || cal == "dangi")
		return 1;
	if(cal == "coptic" || cal == "indian")
		return 1;
	if(cal == "ethiopic" || cal == "ethioaa" || cal == "islamic" ||
	   cal == "islamic-civil" || cal == "islamic-tbla" ||
	   cal == "islamic-umalqura" || cal == "persian")
		return 1;
	return 0;
}

tdfdiv(a: int, b: int): int
{
	q := a / b;
	if(a % b != 0 && ((a < 0) != (b < 0)))
		q--;
	return q;
}

tdfmod(a: int, b: int): int
{
	return a - b * tdfdiv(a, b);
}

# Nowruz (1 Farvardin) March day for Persian years 1206-1498, from the
# Iranian calendar authority table (see test262 persian-new-year-dates).
tdpnoz(y: int): int
{
	if(y < 1206 || y > 1498)
		return 0;
	s := "DCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCBCCCBCCCBCCCBCCCBCCCBCCCBCCCBCCCBBCCCCDDCCDDCCDDCCDDCCDDCCDDCCDDCCCDCCCDCCCDCCCDCCCDCCCDCCCDCCCDCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCBCCCBCCCBCCCBCCCBCCCBCCCBCCCBCCCBBCCBBCCBBCCBBCCBBCCBBCCBBCCBBCCBBBCBBBCBBBCBBBCBBBCBBBCBBBCBBBCBBBBBBBBCCCCCCCCCCCCCCCCCCCC";
	return s[y - 1206] - 65 + 19;
}

# JDN of 1 Farvardin of Persian year y
tdpstart(y: int): int
{
	nz := tdpnoz(y);
	if(nz >= 19)
		return daysfrom(y + 621, 3, nz) + 2440588;
	epbase := y - 474;
	epyear := 474 + tdfmod(epbase, 2820);
	return 1948321 + (epyear - 1) * 365 +
		tdfdiv(epbase, 2820) * 1029983 +
		tdfdiv(epyear * 682 - 110, 2816);
}

tdpdim(y: int, m: int): int
{
	if(m <= 6)
		return 31;
	if(m <= 11)
		return 30;
	return tdpstart(y + 1) - tdpstart(y) - 336;
}

# JDN to Persian date; jd is a Julian day number
tdpfromjd(jd: int): (int, int, int)
{
	y := int (real (jd - 1948321) / 365.2424);
	if(tdpstart(y) > jd)
		y--;
	for(guard := 0; guard < 8; guard++){
		if(tdpstart(y) > jd)
			y--;
		else if(tdpstart(y + 1) <= jd)
			y++;
		else
			break;
	}
	doy := jd - tdpstart(y);
	if(doy < 186)
		return (y, doy / 31 + 1, doy % 31 + 1);
	dd := doy - 186;
	return (y, dd / 30 + 7, dd % 30 + 1);
}

# Umm al-Qura: ICU month-length bitmask per year 1300-1600, three hex
# digits per year; year start = linear estimate plus a per-year correction.
tdumhx(c: int): int
{
	if(c <= '9')
		return c - '0';
	return c - 'A' + 10;
}

tdumstart(y: int): int
{
	if(y < 1300 || y > 1600)
		return islamicStart(y) - 1948440;
	fx := "BBABABBBBBABBBBBBBABCBCCBBBBCBBBBBBBCBBBBBCBBAABBBCBBABBBCCBBBBBBBBABBBCCBBABCBCCBBABCBBBABCBCBBBABBBBAABABCBBBABBBCBBBBBCBBAABBBCBBAABABBAABABABBAABBBBBBABCBCCBBABCBBBBBCBCBBBABCBBAABBBCBBBBBBBCBBBBBCBBABBBCCBBABCBCCBBBBCBBBABBBCBBBABBBBBABABCBBBABCBCBBBBBCBBABBBBCBBBABBBBAABABCBBAABBCCBBABBBBCBBBBC";
	return int truncr(354.36720 * real (y - 1300) + 460322.55) +
		(fx[y - 1300] - 65 - 1);
}

tdumlen(y: int, m: int): int
{
	if(y < 1300 || y > 1600){
		if(m == 12 && (14 + 11 * y) % 30 < 11)
			return 30;
		if(m % 2 == 1)
			return 30;
		return 29;
	}
	s := "AAAD54EC96D46EA36CAAD5556A9792BA95D4ADA55CD2D69574AB54B6A5AD4AEA4F51768B6A5AD52D695B49DA4DD26D955AC9B62BAA5B52BA956CAAE92F49762B6956ACABA4BD25D92DC96D54DAA5B52BA55B49B655729754B6A3752B6556AAAB52BC95D4ADA55CAAD69574AB94BAA5B52B6A5752768B745B5555A95B49DA4DD26E936AAAD54DB25D52DA95B4ABA55B49B64B715B4AB5A55D25E92EC96D4AE996B4ABA93D49DA4DB2AB94BAA5B52BA95B2AB5555C4BD23D91DA95B4AB5A56D2B693B49B6556A9754B6A56CAAD555B29B92BA95D4ADA55AAAB595749764BAA5B52B6A56E4DB25B52B6A5AD2AE92F49764B6A56ACAD655D49DA4DD16D955AA5B52DA95B4AD5956CA6E4AEA4F52B6956AAAB54BD25D92EA96D4ADA95B4ABA55B29B54D6A97547693749B5556AA6B52BA8BD46DA35CAAD64DB26B94BAA5B52B695751768B725B52B5655B49DA4ED16D8B6AA6D52DA95D4ADA95B4AB653729762BA95B2AB5555B25D92EC96D2AE956B4ABA55D29D54DAA9B54BAA3B49BA4DAAAAD52DA95D45EA2EC9AD556B26B94BAA5D52DA95B52BA8BB45B92DA95AB4ADA4ED16E8B6A56D535695D4ADA8DD46DA55B29D62BB15B4AB955AAAAE92EC8F5276956AAAD655D29D";
	i := (y - 1300) * 3;
	mask := (tdumhx(s[i]) << 8) | (tdumhx(s[i + 1]) << 4) |
		tdumhx(s[i + 2]);
	if((mask & (1 << (12 - m))) != 0)
		return 30;
	return 29;
}

tdumjdn(y: int, m: int, d: int): int
{
	if(y < 1300 || y > 1600)
		return islamicJdn(y, m, d);
	ms := tdumstart(y);
	for(i := 1; i < m; i++)
		ms += tdumlen(y, i);
	return ms + 1948440 + (d - 1);
}

tdumfromjd(jd: int): (int, int, int)
{
	days := jd - 1948440;
	if(days < tdumstart(1300) || days >= tdumstart(1601))
		return islamicFrom(jd);
	y := int truncr((real days - 460322.55) / 354.36720) + 1299;
	for(guard := 0; guard < 8; guard++){
		if(tdumstart(y) > days)
			y--;
		else if(tdumstart(y + 1) <= days)
			y++;
		else
			break;
	}
	doy := days - tdumstart(y);
	m := 1;
	while(m < 12 && doy >= tdumlen(y, m)){
		doy -= tdumlen(y, m);
		m++;
	}
	return (y, m, doy + 1);
}

tdc2i(cal: string, y: int, mo: int, d: int): (int, int, int)
{
	jdn := 0;
	if(cal == "iso8601" || cal == "gregory" || cal == "japanese")
		return (y, mo, d);
	if(cal == "buddhist")
		return (y - 543, mo, d);
	if(cal == "roc")
		return (y + 1911, mo, d);
	if(cal == "persian"){
		off := (mo - 1) * 31;
		if(mo > 7)
			off = 186 + (mo - 7) * 30;
		jdn = tdpstart(y) + off + d - 1;
		return civilfrom(jdn - 2440588);
	}
	if(cal == "islamic-umalqura"){
		jdn = tdumjdn(y, mo, d);
		return civilfrom(jdn - 2440588);
	}
	if(cal == "hebrew"){
		hday := hnewyear(y);
		for(k := 1; k < mo; k++)
			hday = hday + hmonthlen(y, k);
		hday = hday + d - 1;
		(ry0, rm0, rd0) := civilfrom(hday);
		return (ry0, rm0, rd0);
	}
	if(cal == "chinese" || cal == "dangi"){
		cd0 := chn_mstart(cal, y, mo) + d - 1;
		(ry1, rm1, rd1) := civilfrom(cd0);
		return (ry1, rm1, rd1);
	}
	if(cal == "ethiopic")
		jdn = ethjdn(y, mo, d);
	else if(cal == "ethioaa")
		jdn = ethjdn(y - 5500, mo, d);
	else if(cal == "coptic")
		jdn = ethjdn(y + 276, mo, d);
	else if(cal == "indian")
		jdn = indianJdn(y, mo, d);
	else if(cal == "islamic-tbla")
		jdn = islamicJdn(y, mo, d) - 1;
	else
		jdn = islamicJdn(y, mo, d);
	(ry, rm, rd) := civilfrom(jdn - 2440588);
	return (ry, rm, rd);
}

tdi2c(cal: string, iy: int, im: int, id: int): (int, int, int)
{
	if(cal == "iso8601" || cal == "gregory" || cal == "japanese")
		return (iy, im, id);
	if(cal == "buddhist")
		return (iy + 543, im, id);
	if(cal == "roc")
		return (iy - 1911, im, id);
	jdn := daysfrom(iy, im, id) + 2440588;
	if(cal == "persian")
		return tdpfromjd(jdn);
	if(cal == "islamic-umalqura")
		return tdumfromjd(jdn);
	if(cal == "ethiopic")
		return ethfrom(jdn);
	if(cal == "ethioaa"){
		(e1, m1, d1) := ethfrom(jdn);
		return (e1 + 5500, m1, d1);
	}
	if(cal == "coptic"){
		(e2, m2, d2) := ethfrom(jdn);
		return (e2 - 276, m2, d2);
	}
	if(cal == "indian")
		return indianFrom(jdn);
	if(cal == "hebrew"){
		(hy0, hm0, hd0) := hfromd(jdn - 2440588);
		return (hy0, hm0, hd0);
	}
	if(cal == "chinese" || cal == "dangi"){
		(cy0, cm0, cd0) := chn_fromd(cal, jdn - 2440588);
		return (cy0, cm0, cd0);
	}
	if(cal == "islamic-tbla"){
		(y1, m1, d1) := islamicFrom(jdn + 1);
		return (y1, m1, d1);
	}
	return islamicFrom(jdn);
}

tdcaljdn(cal: string, y: int, m: int, d: int): int
{
	if(cal == "hebrew"){
		hday := hnewyear(y);
		for(k := 1; k < m; k++)
			hday = hday + hmonthlen(y, k);
		return hday + d - 1 + 2440588;
	}
	if(cal == "chinese" || cal == "dangi")
		return chn_mstart(cal, y, m) + d - 1 + 2440588;
	if(cal == "ethiopic")
		return ethjdn(y, m, d);
	if(cal == "ethioaa")
		return ethjdn(y - 5500, m, d);
	if(cal == "coptic")
		return ethjdn(y + 276, m, d);
	if(cal == "indian")
		return indianJdn(y, m, d);
	if(cal == "persian"){
		off := (m - 1) * 31;
		if(m > 7)
			off = 186 + (m - 7) * 30;
		return tdpstart(y) + off + d - 1;
	}
	if(cal == "islamic-umalqura")
		return tdumjdn(y, m, d);
	if(cal == "islamic-tbla")
		return islamicJdn(y, m, d) - 1;
	return islamicJdn(y, m, d);
}

tdmaxmonth(cal: string): int
{
	if(cal == "coptic" || cal == "ethiopic" || cal == "ethioaa")
		return 13;
	return 12;
}

tdleapcal(cal: string): int
{
	return cal == "hebrew" || cal == "chinese" || cal == "dangi";
}

tdcalmonthsy(cal: string, y: int): int
{
	if(cal == "hebrew")
		return hmonths(y);
	if(cal == "chinese" || cal == "dangi")
		return chn_mpy(cal, y);
	return tdcalmonths(cal);
}

tdcaldim(cal: string, y: int, m: int): int
{
	if(cal == "persian")
		return tdpdim(y, m);
	if(cal == "hebrew")
		return hmonthlen(y, m);
	if(cal == "chinese" || cal == "dangi")
		return chn_mlen(cal, y, m);
	if(cal == "ethiopic" || cal == "ethioaa" || cal == "coptic"){
		if(m == 13){
			yy := y;
			if(cal == "coptic")
				yy = y + 276;
			else if(cal == "ethioaa")
				yy = y - 5500;
			if(yy % 4 == 3)
				return 6;
			return 5;
		}
		return 30;
	}
	if(cal == "indian")
		return indianmonthlen(y, m);
	if(cal == "islamic-umalqura")
		return tdumlen(y, m);
	if(cal == "islamic" || cal == "islamic-civil" ||
	   cal == "islamic-tbla"){
		if(m < 12)
			return int (tdcaljdn(cal, y, m + 1, 1) -
				tdcaljdn(cal, y, m, 1));
		return int (tdcaljdn(cal, y + 1, 1, 1) -
			tdcaljdn(cal, y, m, 1));
	}
	return tddim(y, m);
}

# Reference ISO date for a non-ISO PlainMonthDay: prefer ISO year 1972 and
# step back a year at a time when that month in that year has no such day.
tdpmdref(cal: string, x: JsRead->V, mnum: int, day: int,
         clampit: int): (int, int, int, int)
{
	mc := tdmonthcode(x);
	mcl := tdmonthcode_isL(x);
	# first look for a year where the requested day actually exists
	for(yy := 1972; yy >= 1600; yy--){
		(a1, m1, d1) := tdi2c(cal, yy, 12, 31);
		(a0, m0, d0) := tdi2c(cal, yy, 1, 1);
		for(k := 0; k < 2; k++){
			c := a1;
			if(k == 1)
				c = a0;
			mi := mnum;
			if(mc > 0)
				mi = tchnumof(cal, c, mc, mcl);
			if(mi <= 0 || mi > tdcalmonths(cal))
				continue;
			dim := tdcaldim(cal, c, mi);
			if(day > dim)
				continue;
			(iy, im, id) := tdc2i(cal, c, mi, day);
			if(iy != yy)
				continue;
			(cy2, cm2, cd2) := tdi2c(cal, iy, im, id);
			if(cy2 != c || cm2 != mi || cd2 != day)
				continue;
			if(mc > 0){
				want := "M" + tdpad(mc, 2);
				if(mcl != 0)
					want += "L";
				if(tdcmcode(cal, cy2, cm2) != want)
					continue;
			}
			return (iy, im, id, 1);
		}
	}
	if(clampit == 0)
		return (0, 0, 0, 0);
	# constrain: clamp the day to the longest this month gets, then find
	# the reference year where that day exists.
	maxd := 1;
	for(yw := 1972; yw >= 1800; yw--){
		(g1, h1, i1) := tdi2c(cal, yw, 12, 31);
		(g0, h0, i0) := tdi2c(cal, yw, 1, 1);
		for(kw := 0; kw < 2; kw++){
			cw := g1;
			if(kw == 1)
				cw = g0;
			miw := mnum;
			if(mc > 0)
				miw = tchnumof(cal, cw, mc, mcl);
			if(miw <= 0 || miw > tdcalmonths(cal))
				continue;
			dimw := tdcaldim(cal, cw, miw);
			if(dimw > maxd)
				maxd = dimw;
		}
	}
	dd := day;
	if(dd > maxd)
		dd = maxd;
	for(yz := 1972; yz >= 1600; yz--){
		(b1, n1, e1) := tdi2c(cal, yz, 12, 31);
		(b0, n0, e0) := tdi2c(cal, yz, 1, 1);
		for(kk := 0; kk < 2; kk++){
			c2 := b1;
			if(kk == 1)
				c2 = b0;
			mi2 := mnum;
			if(mc > 0)
				mi2 = tchnumof(cal, c2, mc, mcl);
			if(mi2 <= 0 || mi2 > tdcalmonths(cal))
				continue;
			dim2 := tdcaldim(cal, c2, mi2);
			if(dd > dim2)
				continue;
			(iy2, im2, id2) := tdc2i(cal, c2, mi2, dd);
			if(iy2 != yz)
				continue;
			(cy3, cm3, cd3) := tdi2c(cal, iy2, im2, id2);
			if(cy3 != c2 || cm3 != mi2 || cd3 != dd)
				continue;
			return (iy2, im2, id2, 1);
		}
	}
	return (0, 0, 0, 0);
}

tdcaladdmonths(cal: string, y: int, m: int, d: int,
               months: int): (int, int, int)
{
	ny: int;
	nm: int;
	if(cal == "chinese" || cal == "dangi"){
		idx := chn_mcum(cal, y) + (m - 1) + months;
		ny = CHN_Y0 + tdtrunc(real idx / 12.368);
		if(ny < CHN_Y0) ny = CHN_Y0;
		if(ny > CHN_Y0 + CHN_N - 1) ny = CHN_Y0 + CHN_N - 1;
		for(guard := 0; guard < 16; guard++){
			if(chn_mcum(cal, ny) > idx)
				ny--;
			else if(chn_mcum(cal, ny + 1) <= idx)
				ny++;
			else
				break;
		}
		nm = idx - chn_mcum(cal, ny) + 1;
	}else if(cal == "hebrew"){
		idx := hcum(y) + (m - 1) + months;
		ny = tfloor(idx * 19 + 234, 235);
		for(guard := 0; guard < 8; guard++){
			if(hcum(ny) > idx)
				ny--;
			else if(hcum(ny + 1) <= idx)
				ny++;
			else
				break;
		}
		nm = idx - hcum(ny) + 1;
	}else{
		mpy := tdcalmonthsy(cal, y);
		tot := y * mpy + (m - 1) + months;
		ny = tfloor(tot, mpy);
		nm = tot - ny * mpy + 1;
	}
	dim := tdcaldim(cal, ny, nm);
	nd := d;
	if(nd > dim){
		if(tdreject != 0)
			errthrow(E_RANGE, "invalid date");
		nd = dim;
	}
	return (ny, nm, nd);
}

tdcalmonths(cal: string): int
{
	if(cal == "ethiopic" || cal == "ethioaa" || cal == "coptic")
		return 13;
	return 12;
}

tdcalyear(o: ref JsRead->Obj): int
{
	cal := tdcalv(o);
	if(cal == "roc")
		return o.ty - 1911;
	if(cal == "buddhist")
		return o.ty + 543;
	if(cal == "gregory" || cal == "japanese" || cal == "iso8601")
		return o.ty;
	return o.ty;
}

#define-style helpers
tdyear2iso(y: int, cal: string): int
{
	if(cal == "roc")
		return y + 1911;
	if(cal == "buddhist")
		return y - 543;
	return y;
}

tdcalv(o: ref JsRead->Obj): string
{
	if(o.boxed == "")
		return "iso8601";
	return o.boxed;
}

tdknowncal(cal: string): int
{
	l := array[] of {"iso8601", "gregory", "japanese", "roc", "buddhist",
		"ethiopic", "ethioaa", "coptic", "indian", "persian",
		"islamic-civil", "islamic-tbla", "islamic-umalqura",
		"hebrew", "chinese", "dangi"};
	for(i := 0; i < len l; i++)
		if(l[i] == cal)
			return 1;
	return 0;
}

tdcheckcal(v: JsRead->V)
{
	if(v.tag == JsRead->VUNDEF)
		return;
	if(v.tag == JsRead->VOBJ){
		if(v.o.cls == TD_PDATE || v.o.cls == TD_DATETIME ||
		   v.o.cls == TD_PYM || v.o.cls == TD_PMD ||
		   v.o.cls == TD_ZDT)
			return;
		typethrow("calendar must be a string");
	}
	if(v.tag == JsRead->VNULL)
		typethrow("calendar must be a string");
	if(v.tag != JsRead->VSTR)
		typethrow("calendar must be a string");
	if(tdisoform(v.s) != 0){
		ss := v.s;
		for(bi := 0; bi < len ss; bi++){
			if(ss[bi] != '[')
				continue;
			bi2 := bi + 1;
			while(bi2 < len ss && ss[bi2] != ']')
				bi2++;
			ann := ss[bi+1:bi2];
			pre := 0;
			if(len ann > 0 && ann[0] == '!')
				pre = 1;
			if(len ann >= pre + 5 &&
			   ann[pre:pre+5] == "u-ca="){
				aa := tdcalalias(tdlower(ann[pre+5:]));
				if(aa != "iso8601")
					errthrow(E_RANGE,
						"invalid calendar");
			}
			bi = bi2;
		}
	}
	cal := tdcalcanon(v.s);
	if(cal == "")
		errthrow(E_RANGE, "invalid calendar");
}

tdisoform(x: string): int
{
	s := tdstripannot(x);
	if((len s) == 0)
		return 0;
	for(i := 0; i < len s; i++){
		c := s[i];
		if(c >= '0' && c <= '9')
			continue;
		if(c == ':' || c == '-' || c == '+' || c == '.' ||
		   c == ',' || c == 'T' || c == 't' || c == 'Z' || c == 'z' ||
		   c == ' ')
			continue;
		return 0;
	}
	return 1;
}

tdcalalias(l: string): string
{
	if(l == "islamicc")
		return "islamic-civil";
	if(l == "ethiopic-amete-alem")
		return "ethioaa";
	if(l == "gregorian")
		return "gregory";
	return l;
}

tdcalcanon(sx: string): string
{
	if(sx == "")
		errthrow(E_RANGE, "invalid calendar");
	l := tdlower(sx);
	l = tdcalalias(l);
	if(tdknowncal(l))
		return l;
	# a calendar annotation on an ISO string: first u-ca wins
	s := sx;
	i := 0;
	while(i < len s){
		if(s[i] != '['){
			i++;
			continue;
		}
		j := i + 1;
		while(j < len s && s[j] != ']')
			j++;
		if(j >= len s)
			break;
		ann := s[i+1:j];
		pre := 0;
		if((len ann) > 0 && ann[0] == '!')
			pre = 1;
		if(len ann >= pre + 5 && ann[pre:pre+5] == "u-ca="){
			a := tdlower(ann[pre+5:]);
			a = tdcalalias(a);
			if(tdknowncal(a))
				return a;
			return "";
		}
		i = j + 1;
	}
	if(tdisoform(sx)){
		if((len sx) >= 7 && sx[0] == '-' && sx[1:7] == "000000")
			errthrow(E_RANGE, "invalid calendar string");
		return "iso8601";
	}
	return "";
}

tdcalinput(x: JsRead->V): string
{
	if(x.tag == JsRead->VSTR)
		return tdcalcanon(x.s);
	if(x.tag == JsRead->VUNDEF)
		return "";
	if(x.tag == JsRead->VOBJ){
		if(x.o.cls == TD_PDATE || x.o.cls == TD_DATETIME ||
		   x.o.cls == TD_PYM || x.o.cls == TD_PMD ||
		   x.o.cls == TD_ZDT)
			return tdcalv(x.o);
		if(x.o.nkind != OK_SYMBOL){
			cv := getprop(x, "calendar");
			if(cv.tag == JsRead->VUNDEF)
				return "";
			tdcheckcal(cv);
			if(cv.tag == JsRead->VSTR)
				return tdcalcanon(cv.s);
			if(cv.tag == JsRead->VOBJ && cv.o.cls >= TD_PDATE &&
			   cv.o.cls <= TD_ZDT)
				return tdcalv(cv.o);
		}
	}
	typethrow("calendar must be a string");
	return "";
}

tdcheckannots(s: string)
{
	cals := 0;
	calc := 0;
	tzs := 0;
	i := 0;
	while(i < len s){
		if(s[i] != '['){
			i++;
			continue;
		}
		j := i + 1;
		while(j < len s && s[j] != ']')
			j++;
		if(j >= len s)
			errthrow(E_RANGE, "invalid annotation");
		ann := s[i+1:j];
		crit := 0;
		if((len ann) > 0 && ann[0] == '!'){
			crit = 1;
			ann = ann[1:];
		}
		if((len ann) >= 5 && ann[0:5] == "u-ca="){
			if(cals > 0){
				if(crit != 0 || calc != 0)
					errthrow(E_RANGE, "multiple calendar annotations");
			}else{
				cals = 1;
				calc = crit;
			}
			if((len ann) == 5)
				errthrow(E_RANGE, "invalid calendar annotation");
		}else{
			# key=value annotations are calendar-like; plain are time zones
			kveq := 0;
			for(k := 0; k < len ann; k++)
				if(ann[k] == '='){
					kveq = 1;
					break;
				}
			if(kveq != 0){
				for(k := 0; k < len ann; k++){
					if(ann[k] == '=')
						break;
					c := ann[k];
					if(c >= 'A' && c <= 'Z')
						errthrow(E_RANGE, "invalid annotation key");
				}
				if(crit)
					errthrow(E_RANGE, "unknown critical annotation");
			}else{
				tzs++;
				if(tzs > 1)
					errthrow(E_RANGE, "multiple time zone annotations");
			}
		}
		i = j + 1;
	}
}

tdcheckcalannots(s: string)
{
	i := 0;
	while(i < len s){
		if(s[i] != '['){
			i++;
			continue;
		}
		j := i + 1;
		while(j < len s && s[j] != ']')
			j++;
		if(j >= len s)
			return;
		ann := s[i+1:j];
		pre := 0;
		if((len ann) > 0 && ann[0] == '!'){
			pre = 1;
			ann = ann[1:];
		}
		if((len ann) >= 5 && ann[0:5] == "u-ca="){
			a := tdcalalias(tdlower(ann[5:]));
			if(!tdknowncal(a))
				errthrow(E_RANGE, "invalid calendar");
			return;
		}
		i = j + 1;
	}
}

tdnouz(s: string)
{
	l := s;
	for(;;){
		if((len l) == 0 || l[(len l) - 1] != ']')
			break;
		lb := -1;
		for(j := (len l) - 1; j >= 0; j--)
			if(l[j] == '['){
				lb = j;
				break;
			}
		if(lb < 0)
			break;
		l = l[0:lb];
	}
	if((len l) > 0 && (l[(len l) - 1] == 'Z' || l[(len l) - 1] == 'z'))
		errthrow(E_RANGE, "UTC designator is not valid here");
}

tdstripannot(s: string): string
{
	for(;;){
		i := len s;
		if(i == 0 || s[i-1] != ']')
			break;
		lb := -1;
		for(j := i - 1; j >= 0; j--)
			if(s[j] == '['){
				lb = j;
				break;
			}
		if(lb < 0)
			break;
		s = s[0:lb];
	}
	return s;
}

tdparse_date(s: string): (int, int, int, int)
{
	i := 0;
	sign := 1;
	ylen := 4;
	if(len s > 0 && (s[0] == '+' || s[0] == '-')){
		if(s[0] == '-')
			sign = -1;
		i = 1;
		ylen = 6;
	}
	(y, k1) := tdnum(s, i, ylen);
	if(k1 != ylen)
		return (0, 0, 0, 0);
	y = y * sign;
	if(sign < 0 && y == 0)
		return (0, 0, 0, 0);
	i += ylen;
	if(i < len s && s[i] == '-'){
		i++;
		(mo, k) := tdnum(s, i, 2);
		if(k != 2)
			return (0, 0, 0, 0);
		i += 2;
		if(i >= len s || s[i] != '-')
			return (0, 0, 0, 0);
		i++;
		(d, k3) := tdnum(s, i, 2);
		if(k3 != 2)
			return (0, 0, 0, 0);
		if(i + 2 != len s)
			return (0, 0, 0, 0);
		return (y, mo, d, 1);
	}
	# basic format YYYYMMDD
	if(i + 4 != len s)
		return (0, 0, 0, 0);
	(mo2, k4) := tdnum(s, i, 2);
	if(k4 != 2)
		return (0, 0, 0, 0);
	(d2, k5) := tdnum(s, i + 2, 2);
	if(k5 != 2)
		return (0, 0, 0, 0);
	return (y, mo2, d2, 1);
}

tdparse_time(s: string): (int, int, int, int, int, int, int)
{
	i := 0;
	basic := 0;
	kk: int;
	(h, k1) := tdnum(s, i, 2);
	if(k1 != 2)
		return (0, 0, 0, 0, 0, 0, 0);
	i += 2;
	mi := 0;
	se := 0;
	ms := 0;
	us := 0;
	ns := 0;
	if(i == len s)
		return (h, mi, se, ms, us, ns, 1);
	if(s[i] == ':'){
		i++;
	}else if(s[i] >= '0' && s[i] <= '9'){
		basic = 1;
	}else
		return (0, 0, 0, 0, 0, 0, 0);
	(mi, kk) = tdnum(s, i, 2);
	if(kk != 2)
		return (0, 0, 0, 0, 0, 0, 0);
	i += 2;
	if(i == len s)
		return (h, mi, se, ms, us, ns, 1);
	if(basic == 0){
		if(s[i] != ':')
			return (0, 0, 0, 0, 0, 0, 0);
		i++;
	}
	(se, kk) = tdnum(s, i, 2);
	if(kk != 2)
		return (0, 0, 0, 0, 0, 0, 0);
	i += 2;
	if(i < len s && (s[i] == '.' || s[i] == ',')){
		i++;
		frac := "";
		for(; i < len s && s[i] >= '0' && s[i] <= '9'; i++)
			frac += s[i:i+1];
		if(len frac > 9 || len frac == 0)
			return (0, 0, 0, 0, 0, 0, 0);
		while(len frac < 9)
			frac += "0";
		ms = int frac[0:3];
		us = int frac[3:6];
		ns = int frac[6:9];
	}
	if(i != len s)
		return (0, 0, 0, 0, 0, 0, 0);
	return (h, mi, se, ms, us, ns, 1);
}

# ISO UTC offset -> seconds east of UTC (fractional seconds ignored)
tdparse_offset(o: string): (int, int)
{
	n := len o;
	if(n < 3 || (o[0] != '+' && o[0] != '-'))
		return (0, 0);
	sg := 1;
	if(o[0] == '-')
		sg = -1;
	(h, k1) := tdnum(o, 1, 2);
	if(k1 != 2 || h > 23)
		return (0, 0);
	i := 3;
	mi := 0;
	se := 0;
	ext := 0;
	if(i < n){
		if(o[i] == ':'){
			ext = 1;
			i++;
		}else if(!(o[i] >= '0' && o[i] <= '9'))
			return (0, 0);
		(m, k2) := tdnum(o, i, 2);
		if(k2 != 2 || m > 59)
			return (0, 0);
		mi = m;
		i += 2;
	}
	if(i < n){
		if(ext != 0){
			if(o[i] != ':')
				return (0, 0);
			i++;
		}else if(o[i] == ':')
			return (0, 0);
		(x, k3) := tdnum(o, i, 2);
		if(k3 != 2 || x > 59)
			return (0, 0);
		se = x;
		i += 2;
	}
	if(i < n && (o[i] == '.' || o[i] == ',')){
		i++;
		nd := 0;
		for(; i < n && o[i] >= '0' && o[i] <= '9'; i++)
			nd++;
		if(nd == 0 || nd > 9)
			return (0, 0);
	}
	if(i != n)
		return (0, 0);
	return (sg * (h * 3600 + mi * 60 + se), 1);
}

tdvalidtzoff(o: string): int
{
	n := len o;
	if(n < 3 || (o[0] != '+' && o[0] != '-'))
		return 0;
	(h, k1) := tdnum(o, 1, 2);
	if(k1 != 2)
		return 0;
	if(h > 23)
		return 0;
	if(n == 3)
		return 1;
	if(o[3] == ':'){
		if(n != 6)
			return 0;
		(m, k2) := tdnum(o, 4, 2);
		return k2 == 2 && m <= 59;
	}
	if(n == 5){
		(m2, k3) := tdnum(o, 3, 2);
		return k3 == 2 && m2 <= 59;
	}
	return 0;
}

# canonical identifier for a time zone value: IANA name or offset string
tdtzid(v: JsRead->V): string
{
	if(v.tag == JsRead->VOBJ){
		if(v.o.cls == TD_ZDT)
			return v.o.tstr;
		typethrow("time zone must be a string");
	}
	if(v.tag != JsRead->VSTR)
		typethrow("time zone must be a string");
	s := v.s;
	if(s == "")
		errthrow(E_RANGE, "invalid time zone");
	if(s == "Z" || s == "z")
		return "UTC";
	if(len s >= 7 && s[0] == '-' && s[1:7] == "000000")
		errthrow(E_RANGE, "invalid time zone");
	lzs := tdlower(s);
	if(lzs == "utc")
		return "UTC";
	if(tzfind(s) >= 0)
		return s;
	lb := -1;
	for(i := 0; i < len s; i++)
		if(s[i] == '[')
			lb = i;
	if(lb >= 0 && len s > lb + 1 && s[len s - 1] == ']'){
		ann := s[lb+1:len s-1];
		if(len ann > 0 && ann[0] == '!')
			ann = ann[1:];
		if(len ann > 0 && (ann[0] == '+' || ann[0] == '-')){
			if(tdvalidtzoff(ann) == 0)
				errthrow(E_RANGE, "invalid time zone");
			return ann;
		}
		if(ann != "")
			return ann;
	}
	if(s[0] == '+' || s[0] == '-'){
		if(tdvalidtzoff(s) == 0)
			errthrow(E_RANGE, "invalid time zone");
		return s;
	}
	tpos := -1;
	for(i = 0; i < len s; i++)
		if(s[i] == 'T' || s[i] == 't'){
			tpos = i;
			break;
		}
	if(tpos >= 8){
		for(i = tpos; i < len s; i++){
			if(s[i] == 'Z' || s[i] == 'z')
				return "UTC";
			if(s[i] == '+' || s[i] == '-'){
				off := s[i:];
				if(tdvalidtzoff(off) == 0)
					errthrow(E_RANGE, "invalid time zone");
				return off;
			}
		}
	}
	errthrow(E_RANGE, "invalid time zone");
	return "";
}

tdoffsec(o: string): int
{
	sg := 1;
	if(o[0] == '-')
		sg = -1;
	(h, k1) := tdnum(o, 1, 2);
	mi := 0;
	se := 0;
	if(len o >= 6 && o[3] == ':')
		(mi, k1) = tdnum(o, 4, 2);
	if(len o >= 9 && o[6] == ':')
		(se, k1) = tdnum(o, 7, 2);
	return sg * (h * 3600 + mi * 60 + se);
}

tdvalidoff(o: string): int
{
	n := len o;
	if(n < 3 || (o[0] != '+' && o[0] != '-'))
		return 0;
	(h, k1) := tdnum(o, 1, 2);
	if(k1 != 2)
		return 0;
	i := 3;
	if(i == n)
		return 1;
	if(o[i] == ':'){
		(m, k2) := tdnum(o, i + 1, 2);
		if(k2 != 2)
			return 0;
		i = i + 3;
		if(i == n)
			return 1;
		if(o[i] != ':')
			return 0;
		(se, k3) := tdnum(o, i + 1, 2);
		if(k3 != 2)
			return 0;
		i = i + 3;
	}else{
		(m2, k4) := tdnum(o, i, 2);
		if(k4 != 2)
			return 0;
		i = i + 2;
		if(i < n && o[i] != '.' && o[i] != ','){
			(se2, k5) := tdnum(o, i, 2);
			if(k5 != 2)
				return 0;
			i = i + 2;
		}
	}
	if(i < n && (o[i] == '.' || o[i] == ',')){
		i++;
		nf := 0;
		while(i < n && o[i] >= '0' && o[i] <= '9'){
			i++;
			nf++;
		}
		if(nf == 0 || nf > 9)
			return 0;
	}
	if(i != n)
		return 0;
	return 1;
}

tdparse_dt(s0: string): (int, int, int, int, int, int, int, int, int, int)
{
	i: int;
	s := tdstripannot(s0);
	sep := -1;
	for(i = 0; i < len s; i++)
		if(s[i] == 'T' || s[i] == 't' || s[i] == ' '){
			sep = i;
			break;
		}
	if(sep < 0){
		(y0, mo0, d0, ok0) := tdparse_date(s);
		if(!ok0)
			return (0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
		return (y0, mo0, d0, 0, 0, 0, 0, 0, 0, 1);
	}
	(y, mo, d, ok) := tdparse_date(s[0:sep]);
	if(!ok)
		return (0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
	rest := s[sep+1:];
	if(len rest > 0 && (rest[len rest-1] == 'Z' || rest[len rest-1] == 'z'))
		rest = rest[0:len rest-1];
	# strip a numeric offset from the time
	cut := -1;
	for(i = 1; i < len rest; i++)
		if(rest[i] == '+' || rest[i] == '-'){
			cut = i;
			break;
		}
	if(cut >= 0){
		if(tdvalidoff(rest[cut:]) == 0)
			return (0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
		rest = rest[0:cut];
	}
	if(len rest == 0)
		return (0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
	if(len rest == 2 && rest[0] >= '0' && rest[0] <= '9' &&
	   rest[1] >= '0' && rest[1] <= '9')
		return (y, mo, d, int rest, 0, 0, 0, 0, 0, 1);
	(h, mi, se, ms, us, ns, ok2) := tdparse_time(rest);
	if(!ok2)
		return (0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
	return (y, mo, d, h, mi, se, ms, us, ns, 1);
}

tdparse_duration(s: string): (big, big, big, big, big, big, big, big, big, big, int)
{
	y: big; mo: big; w: big; d: big;
	h: big; mi: big; se: big; ms: big; us: big; ns: big;
	y = mo = w = d = big 0;
	h = mi = se = ms = us = ns = big 0;
	subns: big = big 0;
	i: int;
	i = 0;
	neg := 1;
	if(len s > 0 && (s[0] == '-' || s[0] == '+')){
		if(s[0] == '-')
			neg = -1;
		i = 1;
	}
	if(i >= len s || s[i] != 'P')
		return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
	i++;
	intime := 0;
	any := 0;
	prevrank := 99;
	hadfrac := 0;
	while(i < len s){
		if(s[i] == 'T'){
			if(intime != 0)
				return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
			intime = 1;
			prevrank = 99;
			i++;
			continue;
		}
		if(hadfrac != 0)
			return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
		n: big = big 0;
		seen := 0;
		for(; i < len s && s[i] >= '0' && s[i] <= '9'; i++){
			n = n * big 10 + big int s[i] - big 48;
			seen = 1;
		}
		frac := 0;
		fr := 0;
		hasfrac := 0;
		if(i < len s && (s[i] == '.' || s[i] == ',')){
			hasfrac = 1;
			i++;
			for(; i < len s && s[i] >= '0' && s[i] <= '9'; i++){
				if(fr >= 9)
					return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
				frac = frac * 10 + int s[i] - '0';
				fr++;
			}
			if(fr == 0)
				return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
			for(; fr < 9; fr++)
				frac *= 10;
		}
		if(seen == 0 || i >= len s)
			return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
		c := s[i];
		i++;
		if(!intime){
			if(hasfrac != 0)
				return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
			rk := 0;
			if(c == 'Y'){ y = n; rk = 4; }
			else if(c == 'M'){ mo = n; rk = 3; }
			else if(c == 'W'){ w = n; rk = 2; }
			else if(c == 'D'){ d = n; rk = 1; }
			else return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
			if(rk >= prevrank)
				return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
			prevrank = rk;
		}else{
			rk := 0;
			if(c == 'H'){
				h = n;
				subns += big frac * big 3600;
				rk = 3;
			}else if(c == 'M'){
				mi = n;
				subns += big frac * big 60;
				rk = 2;
			}else if(c == 'S'){
				se = n;
				subns += big frac;
				rk = 1;
			}else return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
			if(rk >= prevrank)
				return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
			prevrank = rk;
		}
		hadfrac = hasfrac;
		any = 1;
	}
	if(any == 0)
		return (big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0,big 0, 0);
	mi += subns / big 60000000000;
	rem := subns % big 60000000000;
	se += rem / big 1000000000;
	rem = rem % big 1000000000;
	ms += rem / big 1000000;
	rem = rem % big 1000000;
	us += rem / big 1000;
	ns += rem % big 1000;
	return (big neg * y, big neg * mo, big neg * w, big neg * d,
		big neg * h, big neg * mi, big neg * se, big neg * ms,
		big neg * us, big neg * ns, 1);
}

tdbigstr(av0: big): string
{
	av := av0;
	if(av == big 0)
		return "0";
	s := "";
	while(av > big 0){
		d := int (av % big 10);
		s = sys->sprint("%d", d) + s;
		av = av / big 10;
	}
	return s;
}

tdpadbig9(av0: big): string
{
	av := av0;
	s := "";
	while(av > big 0){
		d := int (av % big 10);
		s = sys->sprint("%d", d) + s;
		av = av / big 10;
	}
	while(len s < 9)
		s = "0" + s;
	return s;
}

tdbigsign(v: big): string
{
	if(v < big 0)
		return "-" + tdbigstr(-v);
	return tdbigstr(v);
}

tdoptfdigits(fv: JsRead->V): (int, int)
{
	if(fv.tag == JsRead->VUNDEF)
		return (0, 0);
	if(fv.tag == JsRead->VINT || fv.tag == JsRead->VREAL){
		fnum := numval(fv);
		if(isnanx(fnum) || isinfx(fnum))
			errthrow(E_RANGE, "invalid fractionalSecondDigits");
		fd := tdrfloor(fnum);
		if(fd < 0 || fd > 9)
			errthrow(E_RANGE, "invalid fractionalSecondDigits");
		return (1, fd);
	}
	if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_SYMBOL)
		typethrow("cannot convert a Symbol to a string");
	pv := toprim(curg, currr, fv, "string");
	ps := strval(pv);
	if(ps == "auto")
		return (0, 0);
	errthrow(E_RANGE, "invalid fractionalSecondDigits");
	return (0, 0);
}

tdzoneopt(v: JsRead->V): string
{
	if(v.tag == JsRead->VOBJ){
		if(v.o.nkind == OK_PLAIN &&
		   (v.o.cls == TD_ZDT || v.o.cls == TD_DATETIME ||
		    v.o.cls == TD_PDATE)){
			z := v.o.tstr;
			if(z == "")
				z = "UTC";
			return z;
		}
		zv := getprop(v, "timeZone");
		if(zv.tag == JsRead->VSTR)
			return tdzoneopt(zv);
	}
	if(v.tag != JsRead->VSTR)
		typethrow("time zone must be a string");
	s := v.s;
	if(s == "UTC" || s == "utc" || s == "Z" || s == "z")
		return "UTC";
	if(tzisname(s) != 0)
		return tzcanon(s);
	if(len s >= 7 && s[0] == '-' && s[1:7] == "000000")
		errthrow(E_RANGE, "invalid time zone");
	if(len s > 0 && (s[0] == '+' || s[0] == '-')){
		okf := 0;
		if(len s == 3)
			okf = 1;
		else if(len s == 5)
			okf = 1;
		else if(len s == 6 && s[3] == ':')
			okf = 1;
		if(okf == 0)
			errthrow(E_RANGE, "invalid time zone");
		(tf, tof) := tzfixed(s);
		if(tf == 0)
			errthrow(E_RANGE, "invalid time zone");
		return s;
	}
	br := -1;
	for(bi := 0; bi < len s; bi++)
		if(s[bi] == '['){
			br = bi;
			break;
		}
	if(br >= 0){
		k := br + 1;
		while(k < len s && s[k] != ']')
			k++;
		if(k >= len s)
			errthrow(E_RANGE, "invalid time zone");
		zone := s[br+1:k];
		if(len zone > 0 && zone[0] == '!')
			zone = zone[1:];
		if(len zone > 0 && (zone[0] == '+' || zone[0] == '-')){
			okf := 0;
			if(len zone == 3 || len zone == 5)
				okf = 1;
			else if(len zone == 6 && zone[3] == ':')
				okf = 1;
			if(okf == 0)
				errthrow(E_RANGE, "invalid time zone");
			(tf2, tof2) := tzfixed(zone);
			if(tf2 == 0)
				errthrow(E_RANGE, "invalid time zone");
			return zone;
		}
		if(zone == "Z" || zone == "z" || zone == "UTC" ||
		   zone == "utc")
			return "UTC";
		if(tzisname(zone) != 0)
			return tzcanon(zone);
		errthrow(E_RANGE, "invalid time zone");
	}
	if(len s > 0 && (s[len s-1] == 'Z' || s[len s-1] == 'z'))
		return "UTC";
	ostart := -1;
	for(i := 10; i < len s; i++)
		if(s[i] == '+' || s[i] == '-')
			ostart = i;
	if(ostart < 0)
		errthrow(E_RANGE, "timeZone is required");
	off := s[ostart:len s];
	okf2 := 0;
	if(len off == 3 || len off == 5)
		okf2 = 1;
	else if(len off == 6 && off[3] == ':')
		okf2 = 1;
	if(okf2 == 0)
		errthrow(E_RANGE, "invalid time zone");
	(tf3, tof3) := tzfixed(off);
	if(tf3 == 0)
		errthrow(E_RANGE, "invalid time zone");
	return off;
}

tdinstant_str3(sec: big, nsec: int, fdigits: int, hasf: int,
               zone: string, zonegiven: int): string
{
	off := tzoffsetat(zone, sec);
	lsec := sec + big off;
	dd := tfloorb(lsec, big 86400);
	sod := lsec - dd * big 86400;
	(y, mo, d) := civilfrom(int dd);
	h := int (sod / big 3600);
	rem := sod - big h * big 3600;
	mi := int (rem / big 60);
	se := int (rem - big mi * big 60);
	out := tdfmtdate(y, mo, d) + "T" +
		tdfmttime2(h, mi, se, nsec / 1000000,
			nsec / 1000 % 1000, nsec % 1000, fdigits, hasf);
	if(zonegiven == 0)
		out += "Z";
	else
		out += tzoffstr(off);
	return out;
}

tddurstr3(o: ref JsRead->Obj, fdigits: int, hasf: int,
          small: string, mode: string): string
{
	fy: big; fmo: big; fw: big; fd: big;
	fh: big; fmi: big; fs: big;
	fms: big; fus: big; fns: big;
	if(o.tarr != nil){
		fy=o.tarr[0]; fmo=o.tarr[1]; fw=o.tarr[2];
		fd=o.tarr[3]; fh=o.tarr[4]; fmi=o.tarr[5];
		fs=o.tarr[6]; fms=o.tarr[7]; fus=o.tarr[8];
		fns=o.tarr[9];
	}else{
		fy=big o.ty; fmo=big o.tm; fw=big o.td; fd=big o.th;
		fh=big o.tmi; fmi=big o.ts; fs=big o.tms;
		fms=big o.tus; fus=big o.tns; fns=o.tbig;
	}
	neg := 0;
	if(fy < big 0 || fmo < big 0 || fw < big 0 || fd < big 0 ||
	   fh < big 0 || fmi < big 0 || fs < big 0 || fms < big 0 ||
	   fus < big 0 || fns < big 0)
		neg = 1;
	if(fy < big 0) fy = -fy;
	if(fmo < big 0) fmo = -fmo;
	if(fw < big 0) fw = -fw;
	if(fd < big 0) fd = -fd;
	if(fh < big 0) fh = -fh;
	if(fmi < big 0) fmi = -fmi;
	if(fs < big 0) fs = -fs;
	if(fms < big 0) fms = -fms;
	if(fus < big 0) fus = -fus;
	if(fns < big 0) fns = -fns;
	explicit := 0;
	dig := 0;
	if(small != ""){
		explicit = 1;
		if(small == "second")
			dig = 0;
		else if(small == "millisecond")
			dig = 3;
		else if(small == "microsecond")
			dig = 6;
		else if(small == "nanosecond")
			dig = 9;
		else
			errthrow(E_RANGE, "invalid smallestUnit");
	}else if(hasf != 0){
		explicit = 1;
		dig = fdigits;
	}
	tsec := fh * big 3600 + fmi * big 60 + fs;
	tsec = tsec + fms / big 1000;
	rmsec := fms % big 1000;
	tsec = tsec + fus / big 1000000;
	rusec := fus % big 1000000;
	tsec = tsec + fns / big 1000000000;
	rusn := fns % big 1000000000;
	sub := rmsec * big 1000000 + rusec * big 1000 + rusn;
	tsec = tsec + sub / big 1000000000;
	sub = sub % big 1000000000;
	if(explicit != 0){
		u := big 1;
		for(k := 0; k < 9 - dig; k++)
			u = u * big 10;
		if(u >= big 1000000000){
			usec := u / big 1000000000;
			q := tsec / usec;
			rsec := tsec - q * usec;
			remns := rsec * big 1000000000 + sub;
			rr := tdroundto(remns, u, mode);
			if(rr >= u){
				tsec = (q + big 1) * usec;
				sub = big 0;
			}else{
				tsec = q * usec + rr / big 1000000000;
				sub = rr % big 1000000000;
			}
		}else{
			rr := tdroundto(sub, u, mode);
			if(rr >= big 1000000000){
				tsec = tsec + big 1;
				sub = rr - big 1000000000;
			}else
				sub = rr;
		}
	}
	if(fd * big 86400 + tsec >= big 9007199254740992)
		errthrow(E_RANGE, "duration field out of range");
	rank := 4;
	if(fy != big 0)
		rank = 10;
	else if(fmo != big 0)
		rank = 9;
	else if(fw != big 0)
		rank = 8;
	else if(fd != big 0)
		rank = 7;
	else if(fh != big 0)
		rank = 6;
	else if(fmi != big 0)
		rank = 5;
	if(rank >= 7){
		dadd := tsec / big 86400;
		fd = fd + dadd;
		tsec = tsec - dadd * big 86400;
	}
	hh := tsec / big 3600;
	tsec = tsec - hh * big 3600;
	mm := tsec / big 60;
	ss := tsec - mm * big 60;
	ff := sub;
	if(rank == 5){
		mm = mm + hh * big 60;
		hh = big 0;
	}else if(rank == 4){
		ss = ss + mm * big 60 + hh * big 3600;
		hh = big 0;
		mm = big 0;
	}
	out := "";
	if(neg != 0)
		out = "-";
	out += "P";
	if(fy != big 0) out += tdbigstr(fy) + "Y";
	if(fmo != big 0) out += tdbigstr(fmo) + "M";
	if(fw != big 0) out += tdbigstr(fw) + "W";
	if(fd != big 0) out += tdbigstr(fd) + "D";
	hasdate := fy != big 0 || fmo != big 0 || fw != big 0 ||
		fd != big 0;
	zeromh := rank == 4;
	secany := ss != big 0 || ff != big 0;
	if(hh != big 0 || mm != big 0 || secany || explicit != 0 ||
	   zeromh){
		out += "T";
		if(hh != big 0) out += tdbigstr(hh) + "H";
		if(mm != big 0) out += tdbigstr(mm) + "M";
		if(secany || explicit != 0 || zeromh){
			out += tdbigstr(ss);
			if(explicit != 0){
				if(dig > 0){
					fr := tdpadbig9(ff);
					out += "." + fr[0:dig];
				}
			}else if(ff != big 0){
				fr := tdpadbig9(ff);
				while(len fr > 0 &&
				   fr[len fr - 1] == '0')
					fr = fr[0:len fr - 1];
				out += "." + fr;
			}
			out += "S";
		}
	}
	return out;
}

tddurstr(o: ref JsRead->Obj): string
{
	if(o.tstr != "" && o.tstr[0] == 'o' && o.tarr != nil &&
	   len o.tarr >= 12){
		negw := 0;
		if(len o.tstr > 3 && o.tstr[3] == '-')
			negw = 1;
		w := wbmk(0, o.tarr[10], o.tarr[11]);
		(q, rem) := wbdiv9(w);
		out := "P";
		if(negw != 0)
			out = "-P";
		out += "T" + wbstr(q);
		if(rem != big 0){
			fs2 := tdpadbig9(rem);
			while(len fs2 > 1 && fs2[len fs2-1] == '0')
				fs2 = fs2[0:len fs2-1];
			out += "." + fs2;
		}
		return out + "S";
	}
	fy: big; fmo: big; fw: big; fd: big;
	fh: big; fmi: big; fs: big;
	fms: big; fus: big; fns: big;
	if(o.tarr != nil){
		fy=o.tarr[0]; fmo=o.tarr[1]; fw=o.tarr[2];
		fd=o.tarr[3]; fh=o.tarr[4]; fmi=o.tarr[5];
		fs=o.tarr[6]; fms=o.tarr[7]; fus=o.tarr[8];
		fns=o.tarr[9];
	}else{
		fy=big o.ty; fmo=big o.tm; fw=big o.td; fd=big o.th;
		fh=big o.tmi; fmi=big o.ts; fs=big o.tms;
		fms=big o.tus; fus=big o.tns; fns=o.tbig;
	}
	out := "P";
	if(fy != big 0) out += tdbigsign(fy) + "Y";
	if(fmo != big 0) out += tdbigsign(fmo) + "M";
	if(fw != big 0) out += tdbigsign(fw) + "W";
	if(fd != big 0) out += tdbigsign(fd) + "D";
	sub := fms * big 1000000 + fus * big 1000 + fns;
	hasT := fh != big 0 || fmi != big 0 || fs != big 0 ||
		fms != big 0 || fus != big 0 || fns != big 0;
	if(hasT){
		out += "T";
		if(fh != big 0) out += tdbigsign(fh) + "H";
		if(fmi != big 0) out += tdbigsign(fmi) + "M";
		if(fs != big 0 || sub != big 0){
			totns := fs * big 1000000000 + sub;
			negf := 0;
			if(totns < big 0){
				negf = 1;
				totns = -totns;
			}
			if(negf != 0)
				out += "-";
			out += tdbigstr(totns / big 1000000000);
			av := totns % big 1000000000;
			if(av != big 0){
				fs2 := tdpadbig9(av);
				while(len fs2 > 1 && fs2[len fs2-1] == '0')
					fs2 = fs2[0:len fs2-1];
				out += "." + fs2;
			}
			out += "S";
		}
	}
	if(out == "P")
		out = "PT0S";
	return out;
}

tdinstant_ns(v: JsRead->V): big
{
	if(v.tag == JsRead->VBIG)
		return v.bigv;
	if(v.tag == JsRead->VINT)
		return big v.b;
	if(v.tag == JsRead->VOBJ && v.o.cls == TD_INSTANT)
		return v.o.tbig;
	return tobig(v);
}

tfloorb(a: big, b: big): big
{
	q := a / b;
	if(a - q * b != big 0 && ((a < big 0) != (b < big 0)))
		q = q - big 1;
	return q;
}

tdsetep(o: ref JsRead->Obj, sec: big, nsec: int)
{
	q := tfloorb(big nsec, big 1000000000);
	o.tsec = sec + q;
	o.tnsec = nsec - int q * 1000000000;
}

tdvalidsec(sec: big): big
{
	if(sec > big 8640000000000 || sec < big -8640000000000)
		errthrow(E_RANGE, "instant out of range");
	return sec;
}

tdepcmp(av: JsRead->V, bv: JsRead->V): int
{
	if(av.o.tsec < bv.o.tsec)
		return -1;
	if(av.o.tsec > bv.o.tsec)
		return 1;
	if(av.o.tnsec < bv.o.tnsec)
		return -1;
	if(av.o.tnsec > bv.o.tnsec)
		return 1;
	return 0;
}

tdinstant_str2(sec: big, nsec: int, fdigits: int, hasf: int): string
{
	days := tfloorb(sec, big 86400);
	sod := sec - days * big 86400;
	h := int (sod / big 3600);
	sod2 := sod - big h * big 3600;
	mi := int (sod2 / big 60);
	se := int (sod2 - big mi * big 60);
	frac := nsec;
	(y, mo, d) := civilfrom(int days);
	out := tdfmtdate(y, mo, d) + "T" +
		tdpad(h, 2) + ":" + tdpad(mi, 2) + ":" + tdpad(se, 2);
	ms := frac / 1000000;
	us := frac / 1000 % 1000;
	ns := frac % 1000;
	if(!hasf){
		if(ns != 0)
			out += "." + tdpad(ms, 3) + tdpad(us, 3) + tdpad(ns, 3);
		else if(us != 0)
			out += "." + tdpad(ms, 3) + tdpad(us, 3);
		else if(ms != 0)
			out += "." + tdpad(ms, 3);
	}else if(fdigits > 0){
		f9 := tdpad(ms, 3) + tdpad(us, 3) + tdpad(ns, 3);
		if(fdigits > 9)
			fdigits = 9;
		out += "." + f9[0:fdigits];
	}
	return out + "Z";
}

tdinstant_str(sec: big, nsec: int): string
{
	days := tfloorb(sec, big 86400);
	sod := sec - days * big 86400;
	h := int (sod / big 3600);
	sod2 := sod - big h * big 3600;
	mi := int (sod2 / big 60);
	se := int (sod2 - big mi * big 60);
	frac := nsec;
	(y, mo, d) := civilfrom(int days);
	out := tdfmtdate(y, mo, d) + "T" +
		tdpad(h, 2) + ":" + tdpad(mi, 2) + ":" + tdpad(se, 2);
	if(frac != 0){
		if(frac % 1000000 == 0)
			out += "." + tdpad(frac / 1000000, 3);
		else if(frac % 1000 == 0)
			out += "." + tdpad(frac / 1000, 6);
		else
			out += "." + tdpad(frac, 9);
	}
	return out + "Z";
}

Dur: adt {
	y, mo, w, d, h, mi, s, ms, us, ns: big;
	ovf: int;		# 1 when wn is authoritative for the time part
	rank: int;		# largest balanced unit present (0 day .. 6 ns)
	wn: ref JsRead->Big;
};

tdbrand(v: JsRead->V, what: string): ref JsRead->Obj
{
	if(v.tag != JsRead->VOBJ || v.o.nkind != OK_PLAIN ||
	   v.o.cls < TD_PDATE || v.o.cls > TD_ZDT)
		typethrow("not a " + what);
	return v.o;
}

tdreaddur(v: JsRead->V): ref Dur
{
	r := ref Dur;
	if(tdis(v, TD_DURATION)){
		o := v.o;
		if(o.tstr != "" && (o.tstr[0] == 'o')){
			r.ovf = 1;
			negw := 0;
			if(len o.tstr > 3 && o.tstr[3] == '-')
				negw = 1;
			lo0: big = big 0;
			hi0: big = big 0;
			if(o.tarr != nil && len o.tarr >= 12){
				lo0 = o.tarr[10];
				hi0 = o.tarr[11];
			}
			r.wn = wbmk(negw, lo0, hi0);
			if(len o.tstr > 4)
				r.rank = int o.tstr[4] - '0';
			return r;
		}
		if(o.tarr != nil){
			r.y=o.tarr[0]; r.mo=o.tarr[1]; r.w=o.tarr[2];
			r.d=o.tarr[3]; r.h=o.tarr[4]; r.mi=o.tarr[5];
			r.s=o.tarr[6]; r.ms=o.tarr[7]; r.us=o.tarr[8];
			r.ns=o.tarr[9];
			return r;
		}
		r.y = big o.ty; r.mo = big o.tm; r.w = big o.td;
		r.d = big o.th; r.h = big o.tmi; r.mi = big o.ts;
		r.s = big o.tms; r.ms = big o.tus;
		r.us = big o.tns; r.ns = o.tbig;
		return r;
	}
	if(v.tag == JsRead->VSTR){
		(y, mo, w, d, h, mi, se, ms, us, ns, ok) := tdparse_duration(v.s);
		if(!ok)
			errthrow(E_RANGE, "invalid duration string");
		r.y = y; r.mo = mo; r.w = w; r.d = d;
		r.h = h; r.mi = mi; r.s = se; r.ms = ms; r.us = us;
		r.ns = ns;
		tdchkdur(r);
		return r;
	}
	if(v.tag != JsRead->VOBJ)
		typethrow("invalid duration-like");
	if(v.o.nkind == OK_LIST || v.o.nkind == OK_SYMBOL)
		typethrow("invalid duration-like");
	if(v.o.nkind == OK_PLAIN &&
	   !hasplain(v.o, "years") && !hasplain(v.o, "months") &&
	   !hasplain(v.o, "weeks") && !hasplain(v.o, "days") &&
	   !hasplain(v.o, "hours") && !hasplain(v.o, "minutes") &&
	   !hasplain(v.o, "seconds") && !hasplain(v.o, "milliseconds") &&
	   !hasplain(v.o, "microseconds") && !hasplain(v.o, "nanoseconds"))
		typethrow("invalid duration-like");
	# fields are read in alphabetical order, once each
	rd := tdfieldreal(v, "days");
	rh := tdfieldreal(v, "hours");
	rus := tdfieldreal(v, "microseconds");
	rms := tdfieldreal(v, "milliseconds");
	rmi := tdfieldreal(v, "minutes");
	rmo := tdfieldreal(v, "months");
	rns := tdfieldreal(v, "nanoseconds");
	rs := tdfieldreal(v, "seconds");
	rw := tdfieldreal(v, "weeks");
	ry := tdfieldreal(v, "years");
	# mixed signs are invalid
	sgnd := 0;
	rf := array[10] of real;
	rf[0]=ry; rf[1]=rmo; rf[2]=rw; rf[3]=rd;
	rf[4]=rh; rf[5]=rmi; rf[6]=rs; rf[7]=rms;
	rf[8]=rus; rf[9]=rns;
	for(ri := 0; ri < 10; ri++){
		if(rf[ri] == 0.0)
			continue;
		vsg := 1;
		if(rf[ri] < 0.0)
			vsg = -1;
		if(sgnd == 0)
			sgnd = vsg;
		else if(sgnd != vsg)
			errthrow(E_RANGE, "mixed-sign duration");
	}
	# calendar fields stay within 2^32 and never overflow
	if(rmo >= 4294967296.0 || rmo <= -4294967296.0 ||
	   rw >= 4294967296.0 || rw <= -4294967296.0 ||
	   ry >= 4294967296.0 || ry <= -4294967296.0)
		errthrow(E_RANGE, "duration field out of range");
	biglim := 9.0e18;
	ovf := rd >= biglim || rd <= -biglim ||
		rh >= biglim || rh <= -biglim ||
		rmi >= biglim || rmi <= -biglim ||
		rs >= biglim || rs <= -biglim ||
		rms >= biglim || rms <= -biglim ||
		rus >= biglim || rus <= -biglim ||
		rns >= biglim || rns <= -biglim;
	if(ovf != 0){
		if(ry != 0.0 || rmo != 0.0 || rw != 0.0)
			errthrow(E_RANGE,
			  "duration is out of range");
		tn := wbmulbig(wbfromrealint(rd),
			big 86400000000000);
		tn = wbadd(tn, wbmulbig(wbfromrealint(rh),
			big 3600000000000), 0);
		tn = wbadd(tn, wbmulbig(wbfromrealint(rmi),
			big 60000000000), 0);
		tn = wbadd(tn, wbmulbig(wbfromrealint(rs),
			big 1000000000), 0);
		tn = wbadd(tn, wbmulbig(wbfromrealint(rms),
			big 1000000), 0);
		tn = wbadd(tn, wbmulbig(wbfromrealint(rus),
			big 1000), 0);
		tn = wbadd(tn, wbfromrealint(rns), 0);
		r.ovf = 1;
		if(rns != 0.0)
			r.rank = 6;
		else if(rus != 0.0)
			r.rank = 5;
		else if(rms != 0.0)
			r.rank = 4;
		else if(rs != 0.0)
			r.rank = 3;
		else if(rmi != 0.0)
			r.rank = 2;
		else if(rh != 0.0)
			r.rank = 1;
		else
			r.rank = 0;
		r.wn = tn;
		tdchkdur(r);
		return r;
	}
	r.d = real2big(rd);
	r.h = real2big(rh);
	r.us = real2big(rus);
	r.ms = real2big(rms);
	r.mi = real2big(rmi);
	r.mo = real2big(rmo);
	r.ns = real2big(rns);
	r.s = real2big(rs);
	r.w = real2big(rw);
	r.y = real2big(ry);
	sgn := 0;
	vals := array[10] of big;
	vals[0]=r.y; vals[1]=r.mo; vals[2]=r.w;
	vals[3]=r.d; vals[4]=r.h; vals[5]=r.mi;
	vals[6]=r.s; vals[7]=r.ms; vals[8]=r.us;
	vals[9]=r.ns;
	for(vi := 0; vi < 10; vi++){
		if(vals[vi] == big 0)
			continue;
		vs := 1;
		if(vals[vi] < big 0)
			vs = -1;
		if(sgn == 0)
			sgn = vs;
		else if(sgn != vs)
			errthrow(E_RANGE, "mixed-sign duration");
	}
	tdchkdur(r);
	return r;
}

# the whole duration must fit in ±(2^53 - 1) seconds
# rebalance a duration's time part into days/hours/minutes/seconds
tdbalance(r: ref Dur): ref Dur
{
	o := ref Dur;
	o.y = r.y; o.mo = r.mo; o.w = r.w;
	secs := r.d * big 86400 + r.h * big 3600 +
		r.mi * big 60 + r.s;
	ms := r.ms; us := r.us; ns := r.ns;
	us += ns / big 1000; ns = ns % big 1000;
	ms += us / big 1000; us = us % big 1000;
	secs += ms / big 1000; ms = ms % big 1000;
	frac := ms * big 1000000 + us * big 1000 + ns;
	# keep the whole time part on one side of zero
	neg := 0;
	if(secs < big 0)
		neg = 1;
	else if(secs == big 0 && frac < big 0)
		neg = 1;
	if(neg == 0 && frac < big 0){
		frac += big 1000000000;
		secs -= big 1;
	}else if(neg != 0 && frac > big 0){
		frac -= big 1000000000;
		secs += big 1;
	}
	o.d = secs / big 86400;
	rem := secs % big 86400;
	o.h = rem / big 3600; rem = rem % big 3600;
	o.mi = rem / big 60; o.s = rem % big 60;
	o.ms = frac / big 1000000;
	frac = frac % big 1000000;
	o.us = frac / big 1000;
	o.ns = frac % big 1000;
	return o;
}

# round an exact big integer through float64, as the spec stores duration fields
tfdurfp(x: big): big
{
	return real2big(real x);
}

# Duration.prototype.add/subtract: no calendar units, balance only down from the
# largest unit present in either operand.
tddurwide(r: ref Dur): ref JsRead->Big
{
	tn := wbmulbig(wbfrombig(r.d), big 86400000000000);
	tn = wbadd(tn, wbmulbig(wbfrombig(r.h), big 3600000000000), 0);
	tn = wbadd(tn, wbmulbig(wbfrombig(r.mi), big 60000000000), 0);
	tn = wbadd(tn, wbmulbig(wbfrombig(r.s), big 1000000000), 0);
	tn = wbadd(tn, wbmulbig(wbfrombig(r.ms), big 1000000), 0);
	tn = wbadd(tn, wbmulbig(wbfrombig(r.us), big 1000), 0);
	tn = wbadd(tn, wbfrombig(r.ns), 0);
	return tn;
}

tdadddur2(a: ref Dur, b: ref Dur, sg: int): ref Dur
{
	if(a.ovf != 0 || b.ovf != 0){
		if(a.y != big 0 || a.mo != big 0 || a.w != big 0 ||
		   b.y != big 0 || b.mo != big 0 || b.w != big 0 ||
		   a.d != big 0 || b.d != big 0)
			errthrow(E_RANGE, "duration is out of range");
		aw: ref JsRead->Big;
		bw: ref JsRead->Big;
		if(a.ovf != 0 && a.wn != nil)
			aw = a.wn;
		else
			aw = wbfrombig(a.h * big 3600 + a.mi * big 60 +
				a.s + a.ms / big 1000);
		if(b.ovf != 0 && b.wn != nil)
			bw = b.wn;
		else
			bw = wbfrombig(b.h * big 3600 + b.mi * big 60 +
				b.s + b.ms / big 1000);
		r := ref Dur;
		r.wn = wbadd(aw, bw, 1 - (sg + 1) / 2);
		if(sg < 0)
			r.wn = wbadd(aw, bw, 1);
		else
			r.wn = wbadd(aw, bw, 0);
		r.ovf = 1;
		if(a.rank > b.rank)
			r.rank = a.rank;
		else
			r.rank = b.rank;
		rtot := real(r.wn.limbs[0]) +
			real(r.wn.limbs[1]) * 1.0e18;
		if(r.wn.neg != 0)
			rtot = -rtot;
		limns := 9007199254740992.0 * 1.0e9;
		if(r.rank >= 4){
			fac := 1000000.0;
			if(r.rank == 5)
				fac = 1000.0;
			else if(r.rank == 6)
				fac = 1.0;
			fld := mt->floor(rtot / fac);
			rn := fld * fac;
			if(rn >= limns || rn <= -limns)
				errthrow(E_RANGE, "duration out of range");
		}else if(rtot >= limns || rtot <= -limns)
			errthrow(E_RANGE, "duration out of range");
		return r;
	}
	if(a.y != big 0 || a.mo != big 0 || a.w != big 0 ||
	   b.y != big 0 || b.mo != big 0 || b.w != big 0)
		errthrow(E_RANGE, "calendar units are not allowed without relativeTo");
	lr := 1;
	vals := array[10] of big;
	vals[0]=a.y + big sg * b.y; vals[1]=a.mo + big sg * b.mo;
	vals[2]=a.w + big sg * b.w; vals[3]=a.d + big sg * b.d;
	vals[4]=a.h + big sg * b.h; vals[5]=a.mi + big sg * b.mi;
	vals[6]=a.s + big sg * b.s; vals[7]=a.ms + big sg * b.ms;
	vals[8]=a.us + big sg * b.us; vals[9]=a.ns + big sg * b.ns;
	if(vals[3] != big 0)
		lr = 7;
	else if(vals[4] != big 0)
		lr = 6;
	else if(vals[5] != big 0)
		lr = 5;
	else if(vals[6] != big 0)
		lr = 4;
	else if(vals[7] != big 0)
		lr = 3;
	else if(vals[8] != big 0)
		lr = 2;
	else if(vals[9] != big 0)
		lr = 1;
	r := ref Dur;
	if(lr >= 4){
		secs := vals[3] * big 86400 + vals[4] * big 3600 +
			vals[5] * big 60 + vals[6];
		ms := vals[7]; us := vals[8]; ns := vals[9];
		us += ns / big 1000; ns = ns % big 1000;
		ms += us / big 1000; us = us % big 1000;
		secs += ms / big 1000; ms = ms % big 1000;
		rem := ms * big 1000000 + us * big 1000 + ns;
		if(rem < big 0 && secs > big 0){
			secs = secs - big 1;
			rem = rem + big 1000000000;
		}else if(rem > big 0 && secs < big 0){
			secs = secs + big 1;
			rem = rem - big 1000000000;
		}
		if(secs >= big 9007199254740992 ||
		   secs <= -big 9007199254740992)
			errthrow(E_RANGE, "duration out of range");
		if(lr >= 7){
			r.d = secs / big 86400;
			secs = secs % big 86400;
		}
		if(lr >= 6){
			r.h = secs / big 3600;
			secs = secs % big 3600;
		}
		if(lr >= 5){
			r.mi = secs / big 60;
			secs = secs % big 60;
		}
		if(lr >= 4)
			r.s = secs;
		r.ms = rem / big 1000000;
		rem = rem % big 1000000;
		r.us = rem / big 1000;
		r.ns = rem % big 1000;
	}else if(lr == 3){
		ns := vals[9];
		us := vals[8] + ns / big 1000;
		ns = ns % big 1000;
		ms := vals[7] + us / big 1000;
		us = us % big 1000;
		rem := us * big 1000 + ns;
		if(rem < big 0 && ms > big 0){
			ms = ms - big 1;
			rem = rem + big 1000000;
		}else if(rem > big 0 && ms < big 0){
			ms = ms + big 1;
			rem = rem - big 1000000;
		}
		r.ms = ms;
		us = rem / big 1000;
		ns = rem % big 1000;
		if(ns < big 0 && us > big 0){
			us = us - big 1;
			ns = ns + big 1000;
		}else if(ns > big 0 && us < big 0){
			us = us + big 1;
			ns = ns - big 1000;
		}
		r.us = us; r.ns = ns;
	}else if(lr == 2){
		ns := vals[9];
		us := vals[8] + ns / big 1000;
		ns = ns % big 1000;
		if(ns < big 0 && us > big 0){
			us = us - big 1;
			ns = ns + big 1000;
		}else if(ns > big 0 && us < big 0){
			us = us + big 1;
			ns = ns - big 1000;
		}
		r.us = us; r.ns = ns;
	}else
		r.ns = vals[9];
	r.d = tfdurfp(r.d); r.h = tfdurfp(r.h); r.mi = tfdurfp(r.mi);
	r.s = tfdurfp(r.s); r.ms = tfdurfp(r.ms); r.us = tfdurfp(r.us);
	r.ns = tfdurfp(r.ns);
	tdchkdur(r);
	return r;
}

tdchkdur(r: ref Dur)
{
	if(r.ovf != 0 && r.wn != nil){
		lim := wbmk(0, big 254740991999999999, big 9007199);
		if(wbcmpmag(r.wn, lim) > 0)
			errthrow(E_RANGE, "duration out of range");
		return;
	}
	# every non-zero field must have the same sign
	vals0 := array[10] of big;
	vals0[0]=r.y; vals0[1]=r.mo; vals0[2]=r.w; vals0[3]=r.d;
	vals0[4]=r.h; vals0[5]=r.mi; vals0[6]=r.s; vals0[7]=r.ms;
	vals0[8]=r.us; vals0[9]=r.ns;
	sgn0 := 0;
	for(vi0 := 0; vi0 < 10; vi0++){
		if(vals0[vi0] == big 0)
			continue;
		vs0 := 1;
		if(vals0[vi0] < big 0)
			vs0 = -1;
		if(sgn0 == 0)
			sgn0 = vs0;
		else if(sgn0 != vs0)
			errthrow(E_RANGE, "mixed-sign duration");
	}
	secs: big = r.d * big 86400 + r.h * big 3600 +
		r.mi * big 60 + r.s;
	secs += r.ms / big 1000;
	secs += r.us / big 1000000;
	secs += r.ns / big 1000000000;
	rem := r.ms % big 1000 * big 1000000 +
		r.us % big 1000000 * big 1000 +
		r.ns % big 1000000000;
	secs += rem / big 1000000000;
	if(secs >= big 9007199254740992 ||
	   secs <= -big 9007199254740992)
		errthrow(E_RANGE, "duration out of range");

}

tdfieldbig(v: JsRead->V, lim: real): big
{
	if(v.tag == JsRead->VUNDEF)
		return big 0;
	if(v.tag == JsRead->VBIG)
		typethrow("cannot convert a BigInt to a number");
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("Cannot convert a Symbol to a number");
	z := numval(toprim(curg, currr, v, "number"));
	if(isnanx(z) || isinfx(z))
		errthrow(E_RANGE, "invalid duration field");
	if(z >= lim || z <= -lim)
		errthrow(E_RANGE, "duration field out of range");
	if(mt != nil && z != mt->floor(z) && z != mt->ceil(z))
		errthrow(E_RANGE, "non-integer duration field");
	return real2big(z);
}

tdintbig(v: JsRead->V): big
{
	if(v.tag == JsRead->VUNDEF)
		return big 0;
	if(v.tag == JsRead->VBIG)
		typethrow("cannot convert a BigInt to a number");
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("Cannot convert a Symbol to a number");
	z := numval(toprim(curg, currr, v, "number"));
	if(isnanx(z) || isinfx(z))
		errthrow(E_RANGE, "invalid duration field");
	if(z >= 9.0e18 || z <= -9.0e18)
		errthrow(E_RANGE, "duration field out of range");
	if(mt != nil && z != mt->floor(z) && z != mt->ceil(z))
		errthrow(E_RANGE, "non-integer duration field");
	return real2big(z);
}

tdfieldreal(v: JsRead->V, name: string): real
{
	if(v.tag != JsRead->VOBJ)
		return 0.0;
	x := getprop(v, name);
	if(x.tag == JsRead->VUNDEF)
		return 0.0;
	if(x.tag == JsRead->VBIG)
		typethrow("cannot convert a BigInt to a number");
	if(x.tag == JsRead->VOBJ && x.o.nkind == OK_SYMBOL)
		typethrow("Cannot convert a Symbol to a number");
	z := numval(toprim(curg, currr, x, "number"));
	if(isnanx(z) || isinfx(z))
		errthrow(E_RANGE, "invalid duration field");
	if(mt != nil && z != mt->floor(z) && z != mt->ceil(z))
		errthrow(E_RANGE, "non-integer duration field");
	return z;
}

tdobjbig(v: JsRead->V, name: string): big
{
	if(v.tag != JsRead->VOBJ)
		return big 0;
	x := getprop(v, name);
	if(x.tag == JsRead->VUNDEF)
		return big 0;
	return tdfieldbig(x, 4294967296.0);
}

tdobjbig2(v: JsRead->V, name: string): big
{
	if(v.tag != JsRead->VOBJ)
		return big 0;
	x := getprop(v, name);
	if(x.tag == JsRead->VUNDEF)
		return big 0;
	return tdintbig(x);
}

tdobjint(v: JsRead->V, name: string, def: int): int
{
	if(v.tag != JsRead->VOBJ)
		return def;
	x := getprop(v, name);
	if(x.tag == JsRead->VUNDEF)
		return def;
	if(x.tag == JsRead->VBIG)
		typethrow("cannot convert a BigInt to a number");
	if(x.tag == JsRead->VOBJ && x.o.nkind == OK_SYMBOL)
		typethrow("cannot convert a Symbol to a number");
	z := numval(toprim(curg, currr, x, "number"));
	if(isnanx(z) || isinfx(z))
		errthrow(E_RANGE, "invalid duration field");
	if(z >= 2147483647.0 || z <= -2147483648.0)
		errthrow(E_RANGE, "duration field out of range");
	if(z != real tdtrunc(z))
		errthrow(E_RANGE, "non-integer duration field");
	return tdtrunc(z);
}

tdmonthcode(v: JsRead->V): int
{
	x := getprop(v, "monthCode");
	if(x.tag == JsRead->VUNDEF)
		return -1;
	if(x.tag == JsRead->VOBJ && x.o.nkind == OK_SYMBOL)
		typethrow("monthCode must be a string");
	if(x.tag != JsRead->VSTR){
		x = toprim(curg, currr, x, "string");
		if(x.tag != JsRead->VSTR)
			typethrow("monthCode must be a string");
	}
	ok := 0;
	mo := 0;
	if(len x.s == 3 || (len x.s == 4 && x.s[3] == 'L')){
		if(x.s[0] == 'M' && x.s[1] >= '0' && x.s[1] <= '9' &&
		   x.s[2] >= '0' && x.s[2] <= '9'){
			mo = (int x.s[1] - '0') * 10 + int x.s[2] - '0';
			if(mo >= 1 && mo <= 13)
				ok = 1;
		}
	}
	if(ok == 0)
		errthrow(E_RANGE, "invalid monthCode");
	return mo;
}

tdmonthcodefull(v: JsRead->V, soft: int): (int, int, int)
{
	x := getprop(v, "monthCode");
	if(x.tag == JsRead->VUNDEF)
		return (-1, 0, 0);
	if(x.tag == JsRead->VOBJ && x.o.nkind == OK_SYMBOL)
		typethrow("monthCode must be a string");
	if(x.tag != JsRead->VSTR){
		x = toprim(curg, currr, x, "string");
		if(x.tag != JsRead->VSTR)
			typethrow("monthCode must be a string");
	}
	mo := 0;
	ok := 0;
	isleap := 0;
	if(len x.s == 3 || (len x.s == 4 && x.s[3] == 'L')){
		if(x.s[0] == 'M' && x.s[1] >= '0' && x.s[1] <= '9' &&
		   x.s[2] >= '0' && x.s[2] <= '9'){
			mo = (int x.s[1] - '0') * 10 + int x.s[2] - '0';
			ok = 1;
			if(len x.s == 4)
				isleap = 1;
		}
	}
	if(ok == 0)
		errthrow(E_RANGE, "invalid monthCode");
	return (mo, 1, isleap);
}

tdmonthcode_isL(v: JsRead->V): int
{
	x := getprop(v, "monthCode");
	if(x.tag == JsRead->VSTR && len x.s > 3 && x.s[3] == 'L')
		return 1;
	return 0;
}

tdreject: int;
chn_year: array of int;
chn_leap: array of int;
chn_len: array of int;
dan_year: array of int;
dan_leap: array of int;
dan_len: array of int;

tdsetoverflow(opts: JsRead->V)
{
	tdreject = 0;
	tdobjopts(opts);
	if(opts.tag == JsRead->VOBJ || opts.tag == JsRead->VFUNC ||
	   opts.tag == VNATIVE){
		if(tdoptstr(opts, "overflow", "constrain") == "reject")
			tdreject = 1;
	}
}

tdoverflow(opts: JsRead->V): int
{
	if(opts.tag != JsRead->VOBJ)
		return 1;
	x := getprop(opts, "overflow");
	if(x.tag == JsRead->VUNDEF)
		return 1;
	if(x.tag != JsRead->VSTR || (x.s != "constrain" && x.s != "reject"))
		errthrow(E_RANGE, "invalid overflow");
	if(x.s == "reject")
		return 0;
	return 1;
}

tdclampdate(y: int, mo: int, d: int): (int, int, int)
{
	if(mo < 1) mo = 1;
	if(mo > 12) mo = 12;
	if(d < 1) d = 1;
	dim := tddim(y, mo);
	if(d > dim) d = dim;
	return (y, mo, d);
}

tdaddmonths(y: int, mo: int, d: int, months: int): (int, int, int)
{
	t := y * 12 + (mo - 1) + months;
	ny := t / 12;
	nm := t % 12;
	if(nm < 0){
		nm += 12;
		ny--;
	}
	nm++;
	if(tdreject != 0 && !tdvalid(ny, nm, d))
		errthrow(E_RANGE, "invalid date");
	(y, nm, d) = tdclampdate(ny, nm, d);
	return (y, nm, d);
}

tdacc(o: ref JsRead->Obj, name: string, id: int)
{
	acc := ref JsRead->Obj;
	acc.nkind = OK_ACCESSOR;
	acc.gfn = mknative(id);
	setplain(o, name, mkobj(acc));
	nat("get " + name, id);
}

tdclsname(c: int): string
{
	if(c == TD_PDATE) return "Temporal.PlainDate";
	if(c == TD_PTIME) return "Temporal.PlainTime";
	if(c == TD_DATETIME) return "Temporal.PlainDateTime";
	if(c == TD_DURATION) return "Temporal.Duration";
	if(c == TD_INSTANT) return "Temporal.Instant";
	if(c == TD_PYM) return "Temporal.PlainYearMonth";
	if(c == TD_PMD) return "Temporal.PlainMonthDay";
	if(c == TD_ZDT) return "Temporal.ZonedDateTime";
	return "Temporal";
}

tdgetprop(v: JsRead->V, name: string): JsRead->V
{
	o := v.o;
	c := o.cls;
	if(name == "@@toStringTag")
		return mkstr(tdclsname(c));
	if(name == "toString" || name == "toJSON")
		return mknative(N_TD_TOSTRING);
	if(name == "valueOf")
		return mknative(N_TD_VALUEOF);
	if(name == "equals")
		return mknative(N_TD_EQUALS);
	if(name == "getISOFields")
		return mknative(N_TD_GETISOFIELDS);
	if(c == TD_PDATE){
		if(name == "add") return mknative(N_TD_PDATE_ADD);
		if(name == "subtract") return mknative(N_TD_PDATE_SUB);
		if(name == "with") return mknative(N_TD_PDATE_WITH);
		if(name == "until") return mknative(N_TD_PDATE_UNTIL);
		if(name == "since") return mknative(N_TD_PDATE_SINCE);
		if(name == "toPlainDateTime") return mknative(N_TD_PDATE_TOPDT);
		if(name == "toZonedDateTime") return mknative(N_TD_PDATE_TOZDT);
		if(name == "toPlainYearMonth") return mknative(N_TD_PDATE_TOPYM);
		if(name == "toPlainMonthDay") return mknative(N_TD_PDATE_TOPMD);
		if(name == "withCalendar") return mknative(N_TD_WITHCAL);
	}
	if(c == TD_DATETIME){
		if(name == "add") return mknative(N_TD_PDT_ADD);
		if(name == "subtract") return mknative(N_TD_PDT_SUB);
		if(name == "with") return mknative(N_TD_PDT_WITH);
		if(name == "until") return mknative(N_TD_PDT_UNTIL);
		if(name == "since") return mknative(N_TD_PDT_SINCE);
		if(name == "toPlainDate") return mknative(N_TD_PDT_TODATE);
		if(name == "toPlainTime") return mknative(N_TD_PDT_TOTIME);
		if(name == "toZonedDateTime") return mknative(N_TD_PDT_TOZDT);
		if(name == "withCalendar") return mknative(N_TD_WITHCAL);
		if(name == "round") return mknative(N_TD_PDT_ROUND);
		if(name == "withPlainTime") return mknative(N_TD_PDT_WITHPT);
	}
	if(c == TD_PTIME){
		if(name == "add") return mknative(N_TD_PTIME_ADD);
		if(name == "subtract") return mknative(N_TD_PTIME_SUB);
		if(name == "with") return mknative(N_TD_PTIME_WITH);
		if(name == "until") return mknative(N_TD_PTIME_UNTIL);
		if(name == "since") return mknative(N_TD_PTIME_SINCE);
		if(name == "toPlainDateTime") return mknative(N_TD_PTIME_TOPDT);
		if(name == "round") return mknative(N_TD_PTIME_ROUND);
	}
	if(c == TD_PYM){
		if(name == "add") return mknative(N_TD_PYM_ADD);
		if(name == "subtract") return mknative(N_TD_PYM_SUB);
		if(name == "with") return mknative(N_TD_PYM_WITH);
		if(name == "until") return mknative(N_TD_PYM_UNTIL);
		if(name == "since") return mknative(N_TD_PYM_SINCE);
		if(name == "toPlainDate") return mknative(N_TD_PYM_TODATE);
		if(name == "withCalendar") return mknative(N_TD_WITHCAL);
	}
	if(c == TD_PMD){
		if(name == "with") return mknative(N_TD_PMD_WITH);
		if(name == "toPlainDate") return mknative(N_TD_PMD_TODATE);
		if(name == "withCalendar") return mknative(N_TD_WITHCAL);
	}
	if(c == TD_DURATION){
		if(name == "negated") return mknative(N_TD_DUR_NEGATED);
		if(name == "abs") return mknative(N_TD_DUR_ABS);
		if(name == "with") return mknative(N_TD_DUR_WITH);
		if(name == "round") return mknative(N_TD_DUR_ROUND);
		if(name == "total") return mknative(N_TD_DUR_TOTAL);
		if(name == "add") return mknative(N_TD_DUR_ADD);
		if(name == "subtract") return mknative(N_TD_DUR_SUB);
	}
	if(c == TD_INSTANT || o.cls == TD_INSTANT){
		if(name == "toZonedDateTimeISO")
			return mknative(N_TD_INST_TOZDTISO);
		if(name == "add") return mknative(N_TD_INST_ADD);
		if(name == "subtract") return mknative(N_TD_INST_SUB);
		if(name == "until") return mknative(N_TD_INST_UNTIL);
		if(name == "since") return mknative(N_TD_INST_SINCE);
		if(name == "round") return mknative(N_TD_INST_ROUND);
	}
	if(name == "toLocaleString")
		return mknative(N_TD_TOLOCALE);
	if(name == "calendarId")
		return mkstr(tdcalv(o));
	if(name == "timeZoneId")
		return mkstr(o.tstr);
	if(c == TD_ZDT){
		if(name == "add") return mknative(N_TD_ZDT_ADD);
		if(name == "subtract") return mknative(N_TD_ZDT_SUB);
		if(name == "with") return mknative(N_TD_ZDT_WITH);
		if(name == "until") return mknative(N_TD_ZDT_UNTIL);
		if(name == "since") return mknative(N_TD_ZDT_SINCE);
		if(name == "toInstant") return mknative(N_TD_ZDT_TOINST);
		if(name == "toPlainDate") return mknative(N_TD_ZDT_TODATE);
		if(name == "toPlainTime") return mknative(N_TD_ZDT_TOTIME);
		if(name == "toPlainDateTime") return mknative(N_TD_ZDT_TOPDT);
		if(name == "round") return mknative(N_TD_ZDT_ROUND);
		if(name == "withCalendar") return mknative(N_TD_WITHCAL);
		if(name == "withTimeZone") return mknative(N_TD_ZDT_WITHTZ);
		if(name == "getTimeZoneTransition")
			return mknative(N_TD_ZDT_GETTZTRANS);
		if(name == "withPlainTime") return mknative(N_TD_ZDT_WITHPT);
		if(name == "startOfDay") return mknative(N_TD_ZDT_STARTOFDAY);
		if(name == "offsetNanoseconds") return tdgetfield(v, N_TD_G_OFFSETNS);
		if(name == "offset") return tdgetfield(v, N_TD_G_OFFSET);
		if(name == "hoursInDay") return tdgetfield(v, N_TD_G_HOURSINDAY);
	}
	if(name == "year") return tdgetfield(v, N_TD_G_YEAR);
	if(name == "month") return tdgetfield(v, N_TD_G_MONTH);
	if(name == "monthCode" && c == TD_PMD){
		cpn := tdcalv(o);
		if(tdcalreal(cpn) == 1){
			(cyp, cmp, cdp) := tdi2c(cpn, o.ty, o.tm, o.td);
			return mkstr(tdcmcode(cpn, cyp, cmp));
		}
		if(cpn == "hebrew" || cpn == "chinese" ||
		   cpn == "dangi"){
			(cyp, cmp, cdp) := tdi2c(cpn, o.ty, o.tm, o.td);
			return mkstr(tdcmcode(cpn, cyp, cmp));
		}
		return mkstr("M" + tdpad(o.tm, 2));
	}
	if(name == "day" && c == TD_PMD){
		cpd := tdcalv(o);
		if(tdcalreal(cpd) == 1){
			(cyd, cmd, cdd) := tdi2c(cpd, o.ty, o.tm, o.td);
			return mkint(cdd);
		}
		if(cpd == "hebrew" || cpd == "chinese" ||
		   cpd == "dangi"){
			(cyd, cmd, cdd) := tdi2c(cpd, o.ty, o.tm, o.td);
			return mkint(cdd);
		}
		return mkint(o.td);
	}
	if(name == "monthCode") return tdgetfield(v, N_TD_G_MONTHCODE);
	if(name == "day") return tdgetfield(v, N_TD_G_DAY);
	if(name == "dayOfWeek") return tdgetfield(v, N_TD_G_DAYOFWEEK);
	if(name == "dayOfYear") return tdgetfield(v, N_TD_G_DAYOFYEAR);
	if(name == "weekOfYear") return tdgetfield(v, N_TD_G_WEEKOFYEAR);
	if(name == "daysInMonth") return tdgetfield(v, N_TD_G_DAYSINMONTH);
	if(name == "daysInYear") return tdgetfield(v, N_TD_G_DAYSINYEAR);
	if(name == "inLeapYear") return tdgetfield(v, N_TD_G_INLEAPYEAR);
	if(name == "era") return tdgetfield(v, N_TD_G_ERA);
	if(name == "eraYear") return tdgetfield(v, N_TD_G_ERAYEAR);
	if(name == "monthsInYear") return tdgetfield(v, N_TD_G_MONTHSINYEAR);
	if(name == "hour") return tdgetfield(v, N_TD_G_HOUR);
	if(name == "minute") return tdgetfield(v, N_TD_G_MINUTE);
	if(name == "second") return tdgetfield(v, N_TD_G_SECOND);
	if(name == "millisecond") return tdgetfield(v, N_TD_G_MS);
	if(name == "microsecond") return tdgetfield(v, N_TD_G_US);
	if(name == "nanosecond") return tdgetfield(v, N_TD_G_NS);
	if(name == "years") return tdgetfield(v, N_TD_G_YEARS);
	if(name == "months") return tdgetfield(v, N_TD_G_MONTHS);
	if(name == "weeks") return tdgetfield(v, N_TD_G_WEEKS);
	if(name == "days") return tdgetfield(v, N_TD_G_DAYS);
	if(name == "hours") return tdgetfield(v, N_TD_G_HOURS);
	if(name == "minutes") return tdgetfield(v, N_TD_G_MINUTES);
	if(name == "seconds") return tdgetfield(v, N_TD_G_SECONDS);
	if(name == "milliseconds") return tdgetfield(v, N_TD_G_MILLISECONDS);
	if(name == "microseconds") return tdgetfield(v, N_TD_G_MICROSECONDS);
	if(name == "nanoseconds") return tdgetfield(v, N_TD_G_NANOSECONDS);
	if(name == "sign") return tdgetfield(v, N_TD_G_SIGN);
	if(name == "blank") return tdgetfield(v, N_TD_G_BLANK);
	if(name == "epochMilliseconds") return tdgetfield(v, N_TD_G_EPOCHMS);
	if(name == "epochNanoseconds") return tdgetfield(v, N_TD_G_EPOCHNS);
	if(name == "hasOwnProperty") return mknative(N_HASOWN);
	if(name == "propertyIsEnumerable") return mknative(N_PROPENUM);
	if(name == "isPrototypeOf") return mknative(N_OBJ_ISPROTO);
	return getplain(o, name);
}

tdisoweek(y: int, doy: int, dow: int): int
{
	w := (doy - dow + 10) / 7;
	if(w < 1){
		# last week of the previous year
		py := y - 1;
		pd := daysfrom(y, 1, 1) - daysfrom(py, 1, 1);
		return (pd - ((daysfrom(py,1,1)%7+11)%7 + 6) / 7 + 6) / 7;
	}
	jan1 := (daysfrom(y, 1, 1) % 7 + 11) % 7;
	nweeks := 52;
	if(jan1 == 4 || (jan1 == 3 && tddim(y, 2) == 29))
		nweeks = 53;
	if(w > nweeks)
		return 1;
	return w;
}

tdera(o: ref JsRead->Obj): (string, int)
{
	cal := tdcalv(o);
	y := tdcalyearof(o);
	if(cal == "iso8601")
		return ("", 0);
	if(cal == "gregory"){
		if(y <= 0) return ("bce", 1 - y);
		return ("ce", y);
	}
	if(cal == "roc"){
		if(y <= 0) return ("broc", 1 - y);
		return ("roc", y);
	}
	if(cal == "buddhist")
		return ("be", y);
	if(cal == "japanese"){
		jdn := daysfrom(o.ty, o.tm, o.td);
		if(jdn >= daysfrom(2019, 5, 1)) return ("reiwa", o.ty - 2018);
		if(jdn >= daysfrom(1989, 1, 8)) return ("heisei", o.ty - 1988);
		if(jdn >= daysfrom(1926, 12, 25)) return ("showa", o.ty - 1925);
		if(jdn >= daysfrom(1912, 7, 30)) return ("taisho", o.ty - 1911);
		if(jdn >= daysfrom(1873, 1, 1)) return ("meiji", o.ty - 1867);
		if(o.ty <= 0) return ("bce", 1 - o.ty);
		return ("ce", o.ty);
	}
	if(cal == "indian")
		return ("shaka", y);
	if(cal == "persian")
		return ("ap", y);
	if(cal == "islamic" || cal == "islamic-civil" ||
	   cal == "islamic-tbla" || cal == "islamic-umalqura"){
		if(y <= 0) return ("bh", 1 - y);
		return ("ah", y);
	}
	if(cal == "ethiopic"){
		if(y <= 0) return ("aa", y + 5500);
		return ("am", y);
	}
	if(cal == "ethioaa")
		return ("aa", y);
	if(cal == "coptic")
		return ("am", y);
	if(cal == "hebrew")
		return ("am", y);
	return ("", 0);
}

tdhascaleras(cal: string): int
{
	if(cal == "chinese" || cal == "dangi" || cal == "iso8601")
		return 0;
	return 1;
}

tderaok(era: string, cal: string): int
{
	l := tdlower(era);
	if(cal == "gregory" || cal == "iso8601")
		return l == "ce" || l == "ad" || l == "bce" || l == "bc";
	if(cal == "roc")
		return l == "roc" || l == "broc";
	if(cal == "buddhist")
		return l == "be";
	if(cal == "japanese")
		return l == "ce" || l == "ad" || l == "bce" || l == "bc" ||
			l == "meiji" || l == "taisho" || l == "showa" ||
			l == "heisei" || l == "reiwa";
	if(cal == "indian")
		return l == "shaka";
	if(cal == "persian")
		return l == "ap";
	if(cal == "ethiopic" || cal == "ethioaa" || cal == "coptic" ||
	   cal == "hebrew")
		return l == "am" || l == "aa";
	if(cal == "islamic" || cal == "islamic-civil" ||
	   cal == "islamic-tbla" || cal == "islamic-umalqura")
		return l == "ah" || l == "bh";
	return 0;
}

yv2iso(era: string, ey: int, cal: string): int
{
	if(!tderaok(era, cal))
		errthrow(E_RANGE, "invalid era");
	if(cal == "gregory" || cal == "iso8601"){
		if(era == "bce" || era == "bc")
			return 1 - ey;
		return ey;
	}
	if(cal == "roc"){
		if(era == "broc")
			return 1912 - ey;
		return ey + 1911;
	}
	if(cal == "buddhist")
		return ey - 543;
	if(cal == "islamic" || cal == "islamic-civil" ||
	   cal == "islamic-tbla" || cal == "islamic-umalqura"){
		if(era == "bh")
			return 1 - ey;
		return ey;
	}
	if(cal == "ethioaa")
		return ey;
	if(cal == "ethiopic"){
		if(era == "aa")
			return ey - 5500;
		return ey;
	}
	if(cal == "japanese"){
		if(era == "ce" || era == "ad")
			return ey;
		if(era == "bce" || era == "bc")
			return 1 - ey;
		start := 1868;
		if(era == "taisho") start = 1912;
		else if(era == "showa") start = 1926;
		else if(era == "heisei") start = 1989;
		else if(era == "reiwa") start = 2019;
		return start + ey - 1;
	}
	return ey;
}

tderatocal(era: string, ey: int, cal: string): int
{
	y := yv2iso(era, ey, cal);
	if(cal == "buddhist")
		return y + 543;
	if(cal == "roc")
		return y - 1911;
	return y;
}

tddispyear(cal: string, y: int): int
{
	if(cal == "buddhist")
		return y + 543;
	if(cal == "roc")
		return y - 1911;
	return y;
}

tdcalyearof(o: ref JsRead->Obj): int
{
	cal := tdcalv(o);
	if(tdcalreal(cal) == 1){
		(cy, cm, cd) := tdi2c(cal, o.ty, o.tm, o.td);
		return cy;
	}
	return tdcalyear(o);
}

tdcmcode(caln: string, cy: int, cm: int): string
{
	if(caln == "hebrew" && hleap(cy) != 0){
		if(cm == 6)
			return "M05L";
		if(cm >= 7)
			return "M" + tdpad(cm - 1, 2);
	}
	if(caln == "chinese" || caln == "dangi"){
		lp := chn_lp(caln, cy);
		if(lp != 0){
			if(cm == lp + 1)
				return "M" + tdpad(lp, 2) + "L";
			if(cm > lp + 1)
				return "M" + tdpad(cm - 1, 2);
		}
	}
	return "M" + tdpad(cm, 2);
}

# derive one duration unit from the wide nanosecond total of an overflow
# duration: id is N_TD_G_DAYS .. N_TD_G_NANOSECONDS
tdovfgetfield(o: ref JsRead->Obj, id: int): real
{
	rank := 0;
	if(len o.tstr > 4)
		rank = int o.tstr[4] - '0';
	w := wbmk(0, o.tarr[10], o.tarr[11]);
	qsec: big;
	rem9: big;
	(qw, rw) := wbdivd(w, big 1000000000);
	qsec = wbtrunc(qw);
	rem9 = rw;
	unit := 0;
	case id {
	N_TD_G_DAYS => unit = 0;
	N_TD_G_HOURS => unit = 1;
	N_TD_G_MINUTES => unit = 2;
	N_TD_G_SECONDS => unit = 3;
	N_TD_G_MILLISECONDS => unit = 4;
	N_TD_G_MICROSECONDS => unit = 5;
	N_TD_G_NANOSECONDS => unit = 6;
	* => unit = 0;
	}
	if(unit < rank)
		return 0.0;
	if(rank == 0){
		if(unit == 0)
			return real (qsec / big 86400);
		qsec = qsec % big 86400;
		rank = 1;
	}
	if(rank == 1){
		if(unit == 1)
			return real (qsec / big 3600);
		qsec = qsec % big 3600;
		rank = 2;
	}
	if(rank == 2){
		if(unit == 2)
			return real (qsec / big 60);
		qsec = qsec % big 60;
		rank = 3;
	}
	if(rank == 3){
		if(unit == 3)
			return real qsec;
	}else if(rank == 4){
		if(unit == 4){
			(q4, r4) := wbdivd(w, big 1000000);
			return wb2real(q4);
		}
		rem9 = rem9 % big 1000000;
	}else if(rank == 5){
		if(unit == 5){
			(q5, r5) := wbdivd(w, big 1000);
			return wb2real(q5);
		}
		rem9 = rem9 % big 1000;
	}else if(rank == 6){
		if(unit == 6)
			return wb2real(w);
	}
	if(unit == 4)
		return real (rem9 / big 1000000);
	if(unit == 5)
		return real ((rem9 / big 1000) % big 1000);
	if(unit == 6)
		return real (rem9 % big 1000);
	return 0.0;
}

tdgetfield(v: JsRead->V, id: int): JsRead->V
{
	if(v.tag != JsRead->VOBJ || v.o.nkind != OK_PLAIN)
		typethrow("not a Temporal type");
	o := v.o;
	c := o.cls;
	if(id == N_TD_G_DAYSINWEEK || id == N_TD_G_YEAROFWEEK){
		if(c != TD_PDATE && c != TD_DATETIME && c != TD_ZDT)
			typethrow("not a PlainDate");
	}
	if(id == N_TD_G_OFFSETNS || id == N_TD_G_OFFSET ||
	   id == N_TD_G_HOURSINDAY){
		if(c != TD_ZDT)
			typethrow("not a ZonedDateTime");
	}
	if(id >= N_TD_G_YEAR && id <= N_TD_G_MONTHSINYEAR){
		if(c != TD_PDATE && c != TD_DATETIME && c != TD_PYM && c != TD_ZDT)
			typethrow("not a PlainDate");
	}else if(id >= N_TD_G_HOUR && id <= N_TD_G_NS){
		if(c != TD_PTIME && c != TD_DATETIME && c != TD_ZDT)
			typethrow("not a PlainTime");
	}else if(id >= N_TD_G_YEARS && id <= N_TD_G_NANOSECONDS){
		if(c != TD_DURATION)
			typethrow("not a Duration");
	}else if(id == N_TD_G_EPOCHMS || id == N_TD_G_EPOCHNS){
		if(c != TD_INSTANT && c != TD_ZDT)
			typethrow("not an Instant");
	}
	days := daysfrom(o.ty, o.tm, o.td);
	caln := tdcalv(o);
	cy := tddispyear(caln, o.ty); cm := o.tm; cd := o.td;
	if(tdcalreal(caln) == 1)
		(cy, cm, cd) = tdi2c(caln, o.ty, o.tm, o.td);
	if(id == N_TD_G_YEAR)
		return mkint(cy);
	if(id == N_TD_G_MONTH)
		return mkint(cm);
	if(id == N_TD_G_MONTHCODE)
		return mkstr(tdcmcode(caln, cy, cm));
	if(id == N_TD_G_DAY)
		return mkint(cd);
	if(id == N_TD_G_DAYOFWEEK){
		wd := (days % 7 + 11) % 7;
		if(wd == 0)
			wd = 7;
		return mkint(wd);
	}
	if(id == N_TD_G_DAYSINWEEK)
		return mkint(7);
	if(id == N_TD_G_YEAROFWEEK){
		wd := (days % 7 + 11) % 7;
		if(wd == 0)
			wd = 7;
		(yw, dummy1, dummy2) := civilfrom(days + (4 - wd));
		return mkint(yw);
	}
	if(id == N_TD_G_DAYOFYEAR)
		return mkint(days - daysfrom(o.ty, 1, 1) + 1);
	if(id == N_TD_G_WEEKOFYEAR){
		wd := (days % 7 + 11) % 7;
		if(wd == 0)
			wd = 7;
		return mkint(tdisoweek(o.ty, days - daysfrom(o.ty,1,1) + 1, wd));
	}
	if(tdcalreal(caln) == 1){
		if(id == N_TD_G_MONTHSINYEAR)
			return mkint(tdcalmonthsy(caln, cy));
		if(id == N_TD_G_DAYSINMONTH){
			nm := tdcalmonthsy(caln, cy);
			if(cm < nm)
				return mkint(tdcaljdn(caln, cy, cm + 1, 1) -
					tdcaljdn(caln, cy, cm, 1));
			return mkint(tdcaljdn(caln, cy + 1, 1, 1) -
				tdcaljdn(caln, cy, cm, 1));
		}
		if(id == N_TD_G_DAYSINYEAR)
			return mkint(tdcaljdn(caln, cy + 1, 1, 1) -
				tdcaljdn(caln, cy, 1, 1));
		if(id == N_TD_G_INLEAPYEAR){
			if(caln == "hebrew" || caln == "chinese" ||
			   caln == "dangi")
				return mkbool(tdcalmonthsy(caln, cy) > 12);
			return mkbool((tdcaljdn(caln, cy + 1, 1, 1) -
				tdcaljdn(caln, cy, 1, 1)) > 354 &&
				(tdcaljdn(caln, cy + 1, 1, 1) -
				tdcaljdn(caln, cy, 1, 1)) != 365);
		}
	}
	if(id == N_TD_G_DAYSINMONTH)
		return mkint(tddim(o.ty, o.tm));
	if(id == N_TD_G_DAYSINYEAR)
		return mkint(daysfrom(o.ty+1,1,1) - daysfrom(o.ty,1,1));
	if(id == N_TD_G_INLEAPYEAR)
		return mkbool(tddim(o.ty, 2) == 29);
	if(id == N_TD_G_ERA || id == N_TD_G_ERAYEAR){
		(enm, eyn) := tdera(o);
		if(enm == "")
			return mkundef();
		if(id == N_TD_G_ERA)
			return mkstr(enm);
		return mkint(eyn);
	}
	if(id == N_TD_G_MONTHSINYEAR)
		return mkint(12);
	if(id == N_TD_G_HOUR)
		return mkint(o.th);
	if(id == N_TD_G_MINUTE)
		return mkint(o.tmi);
	if(id == N_TD_G_SECOND)
		return mkint(o.ts);
	if(id == N_TD_G_MS)
		return mkint(o.tms);
	if(id == N_TD_G_US)
		return mkint(o.tus);
	if(id == N_TD_G_NS)
		return mkint(o.tns);
	if(o.cls == TD_DURATION && o.tarr != nil &&
	   o.tstr != "" && o.tstr[0] == 'o' &&
	   (id == N_TD_G_DAYS || id == N_TD_G_HOURS ||
	    id == N_TD_G_MINUTES || id == N_TD_G_SECONDS ||
	    id == N_TD_G_MILLISECONDS ||
	    id == N_TD_G_MICROSECONDS ||
	    id == N_TD_G_NANOSECONDS)){
		return mkreal(tdovfgetfield(o, id));
	}
	if(id == N_TD_G_YEARS){
		if(o.tarr != nil)
			return mknum(real o.tarr[0]);
		return mkint(o.ty);
	}
	if(id == N_TD_G_MONTHS){
		if(o.tarr != nil)
			return mknum(real o.tarr[1]);
		return mkint(o.tm);
	}
	if(id == N_TD_G_WEEKS){
		if(o.tarr != nil)
			return mknum(real o.tarr[2]);
		return mkint(o.td);
	}
	if(id == N_TD_G_DAYS){
		if(o.tarr != nil)
			return mknum(real o.tarr[3]);
		return mkint(o.th);
	}
	if(id == N_TD_G_HOURS){
		if(o.tarr != nil)
			return mknum(real o.tarr[4]);
		return mkint(o.tmi);
	}
	if(id == N_TD_G_MINUTES){
		if(o.tarr != nil)
			return mknum(real o.tarr[5]);
		return mkint(o.ts);
	}
	if(id == N_TD_G_SECONDS){
		if(o.tarr != nil)
			return mknum(real o.tarr[6]);
		return mkint(o.tms);
	}
	if(id == N_TD_G_MILLISECONDS){
		if(o.tarr != nil)
			return mknum(real o.tarr[7]);
		return mkint(o.tus);
	}
	if(id == N_TD_G_MICROSECONDS){
		if(o.tarr != nil)
			return mknum(real o.tarr[8]);
		return mkint(o.tns);
	}
	if(id == N_TD_G_NANOSECONDS){
		if(o.cls == TD_DURATION){
			if(o.tarr != nil)
				return mkreal(real o.tarr[9]);
			return mkreal(real o.tbig);
		}
		return mkint(o.tns);
	}
	if(id == N_TD_G_SIGN || id == N_TD_G_BLANK){
		if(c != TD_DURATION)
			typethrow("not a Duration");
		sg := 0;
		vals := array[10] of big;
		if(o.tarr != nil){
			for(i := 0; i < 10; i++)
				vals[i] = o.tarr[i];
		}else if(o.cls == TD_DURATION){
			vals[0]=big o.ty; vals[1]=big o.tm;
			vals[2]=big o.td; vals[3]=big o.th;
			vals[4]=big o.tmi; vals[5]=big o.ts;
			vals[6]=big o.tms; vals[7]=big o.tus;
			vals[8]=big o.tns; vals[9]=o.tbig;
		}
		nonz := 0;
		for(i := 0; i < 10; i++){
			if(vals[i] != big 0){
				nonz = 1;
				if(vals[i] > big 0)
					sg = 1;
				else
					sg = -1;
				break;
			}
		}
		if(id == N_TD_G_BLANK)
			return mkbool(nonz == 0);
		return mkint(sg);
	}
	if(id == N_TD_G_OFFSETNS)
		return mkbig(big tzoffsetat(o.tstr, o.tsec) *
			big 1000000000);
	if(id == N_TD_G_OFFSET)
		return mkstr(tzoffstr(tzoffsetat(o.tstr, o.tsec)));
	if(id == N_TD_G_TIMEZONEID)
		return mkstr(o.tstr);
	if(id == N_TD_G_HOURSINDAY)
		return mkint(24);
	if(id == N_TD_G_EPOCHMS){
		if(o.cls == TD_INSTANT || o.cls == TD_ZDT){
			m := o.tsec * big 1000 + big (o.tnsec / 1000000);
			return mkreal(real m);
		}
		return mkreal(real o.tbig);
	}
	if(id == N_TD_G_EPOCHNS){
		if(o.cls == TD_INSTANT || o.cls == TD_ZDT)
			return wbmkep(o.tsec, o.tnsec);
		return mkbig(o.tbig);
	}
	return mkundef();
}

tdmkdate(y: int, mo: int, d: int): JsRead->V
{
	o := tdnew(TD_PDATE);
	o.ty = y; o.tm = mo; o.td = d;
	return mkobj(o);
}

tdmktime(h: int, mi: int, se: int, ms: int, us: int, ns: int): JsRead->V
{
	o := tdnew(TD_PTIME);
	o.th = h; o.tmi = mi; o.ts = se; o.tms = ms; o.tus = us; o.tns = ns;
	return mkobj(o);
}

tdmkdur(r: ref Dur): JsRead->V
{
	o := tdnew(TD_DURATION);
	if(r.ovf != 0 && r.wn != nil){
		o.tarr = array[12] of big;
		o.tarr[10] = r.wn.limbs[0];
		o.tarr[11] = r.wn.limbs[1];
		markw := "+";
		if(r.wn.neg != 0)
			markw = "-";
		o.tstr = "ovf" + markw +
			sys->sprint("%d", r.rank);
		o.ty = 0; o.tm = 0; o.td = 0; o.th = 0;
		o.tmi = 0; o.ts = 0; o.tms = 0; o.tus = 0;
		o.tns = 0; o.tbig = big 0;
		return mkobj(o);
	}
	o.tarr = array[10] of big;
	o.tarr[0]=r.y; o.tarr[1]=r.mo; o.tarr[2]=r.w;
	o.tarr[3]=r.d; o.tarr[4]=r.h; o.tarr[5]=r.mi;
	o.tarr[6]=r.s; o.tarr[7]=r.ms; o.tarr[8]=r.us;
	o.tarr[9]=r.ns;
	o.ty = int r.y; o.tm = int r.mo; o.td = int r.w;
	o.th = int r.d; o.tmi = int r.h; o.ts = int r.mi;
	o.tms = int r.s; o.tus = int r.ms; o.tns = int r.us;
	o.tbig = r.ns;
	return mkobj(o);
}

tdtimestr(o: ref JsRead->Obj): string
{
	return tdfmttime(o.th, o.tmi, o.ts, o.tms, o.tus, o.tns);
}

tdtimedate(o: ref JsRead->Obj): string
{
	return tdfmtdate(o.ty, o.tm, o.td) + "T" + tdtimestr(o);
}

tdmindex(cal: string, y: int, m: int): int
{
	if(cal == "hebrew")
		return hcum(y) + (m - 1);
	if(cal == "chinese" || cal == "dangi")
		return chn_mcum(cal, y) + (m - 1);
	return y * tdcalmonthsy(cal, y) + (m - 1);
}

# spec CompareSurpasses for ISO calendar dates
tdc_surpass(sign: int, y: int, mo: int, d: int,
            ty: int, tm: int, td: int): int
{
	if(y != ty)
		return sign * (y - ty) > 0;
	if(mo != tm)
		return sign * (mo - tm) > 0;
	if(d != td)
		return sign * (d - td) > 0;
	return 0;
}

# spec ISODateSurpasses
tdiso_surpasses(sign: int, ay: int, am: int, ad: int,
                by: int, bm: int, bd: int,
                years: int, months: int, weeks: int,
                days: int): int
{
	y0 := ay + years;
	if(tdc_surpass(sign, y0, am, ad, by, bm, bd) != 0)
		return 1;
	yy := y0;
	mm := am;
	if(months != 0){
		m0 := am + months;
		m1 := m0 - 1;
		q := m1 / 12;
		rm := m1 % 12;
		if(rm < 0){
			rm += 12;
			q--;
		}
		yy = y0 + q;
		mm = rm + 1;
		if(tdc_surpass(sign, yy, mm, ad, by, bm, bd) != 0)
			return 1;
	}
	if(weeks == 0 && days == 0)
		return 0;
	rd := ad;
	dim := tddim(yy, mm);
	if(rd > dim)
		rd = dim;
	bday := daysfrom(yy, mm, rd) + 7 * weeks + days;
	(fy, fm, fd) := civilfrom(bday);
	return tdc_surpass(sign, fy, fm, fd, by, bm, bd);
}

tdcsurpreg(sign: int, cy: int, creg: int, cisl: int, cd: int,
           ty: int, treg: int, tisl: int, td: int): int
{
	if(cy != ty)
		return sign * (cy - ty) > 0;
	cr := creg * 2 + cisl;
	tr := treg * 2 + tisl;
	if(cr != tr)
		return sign * (cr - tr) > 0;
	if(cd != td)
		return sign * (cd - td) > 0;
	return 0;
}

tdcalsurp(sign: int, cy: int, cm: int, cd: int,
          ty: int, tm: int, td: int): int
{
	if(cy != ty)
		return sign * (cy - ty) > 0;
	if(cm != tm)
		return sign * (cm - tm) > 0;
	if(cd != td)
		return sign * (cd - td) > 0;
	return 0;
}

tdcalmp(cal: string, y: int, m: int, months: int): (int, int)
{
	if(tdcalreal(cal) == 1){
		(ny, nm, nd) := tdcaladdmonths(cal, y, m, 1, months);
		return (ny, nm);
	}
	(ny, nm, nd) := tdaddmonths(y, m, 1, months);
	return (ny, nm);
}

tdcaladdiso(cal: string, y: int, m: int, d: int,
            years: int, months: int): (int, int, int)
{
	if(tdcalreal(cal) == 1){
		(cy, cm, cd) := tdcaladdup(cal, y, m, d, years, months);
		return tdc2i(cal, cy, cm, cd);
	}
	return tdaddmonths(y, m, d, years * 12 + months);
}

# CalendarDateUntil: whole years, then months, then weeks, then days, each
# candidate compared against the target in the direction of travel. Year and
# month comparisons use the unregulated day, matching ISODateSurpasses.
tddate_until(a0: ref JsRead->Obj, b0: ref JsRead->Obj, largest: string): JsRead->V
{
	cal := tdcalv(a0);
	if(cal != tdcalv(b0))
		errthrow(E_RANGE, "calendars must match");
	isreal := tdcalreal(cal);
	ay := a0.ty; am := a0.tm; ad := a0.td;
	by := b0.ty; bm := b0.tm; bd := b0.td;
	if(isreal == 1){
		(ay, am, ad) = tdi2c(cal, ay, am, ad);
		(by, bm, bd) = tdi2c(cal, by, bm, bd);
	}
	da := daysfrom(a0.ty, a0.tm, a0.td);
	db := daysfrom(b0.ty, b0.tm, b0.td);
	sign := 0;
	if(db > da)
		sign = 1;
	else if(db < da)
		sign = -1;
	r := ref Dur;
	if(sign == 0)
		return tdmkdur(r);
	leapmon := 0;
	reg0 := am;
	isl0 := 0;
	treg0 := bm;
	tisl0 := 0;
	if(cal == "hebrew" || cal == "chinese" || cal == "dangi"){
		leapmon = 1;
		(reg0, isl0) = tchregof(cal, ay, am);
		(treg0, tisl0) = tchregof(cal, by, bm);
	}
	am2 := am;
	years := 0;
	if(largest == "year"){
		cy := sign;
		for(guard := 0; guard < 100000; guard++){
			y2 := ay + cy;
			m2 := am;
			if(leapmon != 0){
				m2 = tchnumof(cal, y2, reg0, isl0);
				if(m2 == 0)
					m2 = tdmissmonth(cal, y2, reg0);
			}
			if(tdcsurpreg(sign, y2, reg0, isl0, ad,
			   by, treg0, tisl0, bd) != 0)
				break;
			years = cy;
			am2 = m2;
			cy += sign;
		}
	}
	months := 0;
	if(largest == "year" || largest == "month"){
		cm := sign;
		for(guard := 0; guard < 100000; guard++){
			(y2, m2) := tdcalmp(cal, ay + years, am2, cm);
			if(tdcalsurp(sign, y2, m2, ad, by, bm, bd) != 0)
				break;
			months = cm;
			cm += sign;
		}
	}
	if(largest == "week"){
		di := db - da;
		r.w = big (di / 7);
		r.d = big (di % 7);
		return tdmkdur(r);
	}
	days := 0;
	if(largest == "day")
		days = db - da;
	else{
		oldrej := tdreject;
		tdreject = 0;
		(iy, im, idd) := tdcaladdiso(cal, ay, am, ad,
			years, months);
		tdreject = oldrej;
		days = db - daysfrom(iy, im, idd);
	}
	if(largest == "year"){
		r.y = big years;
		r.mo = big months;
	}else if(largest == "month")
		r.mo = big months;
	r.d = big days;
	return tdmkdur(r);
}

tdnormunit(u: string): string
{
	if(len u > 1 && u[len u-1] == 's'){
		s := u[0:len u-1];
		if(s == "year" || s == "month" || s == "week" || s == "day" ||
		   s == "hour" || s == "minute" || s == "second" ||
		   s == "millisecond" || s == "microsecond" || s == "nanosecond")
			return s;
	}
	return u;
}

tdDaysInYear2(y: int): int
{
	if((y % 4 == 0 && y % 100 != 0) || y % 400 == 0)
		return 366;
	return 365;
}

tdunitrank(u: string): int
{
	if(u == "nanosecond") return 1;
	if(u == "microsecond") return 2;
	if(u == "millisecond") return 3;
	if(u == "second") return 4;
	if(u == "minute") return 5;
	if(u == "hour") return 6;
	if(u == "day") return 7;
	if(u == "week") return 8;
	if(u == "month") return 9;
	if(u == "year") return 10;
	return 0;
}

tdunitns(u: string): big
{
	if(u == "nanosecond") return big 1;
	if(u == "microsecond") return big 1000;
	if(u == "millisecond") return big 1000000;
	if(u == "second") return big 1000000000;
	if(u == "minute") return big 60000000000;
	if(u == "hour") return big 3600000000000;
	if(u == "day") return big 86400000000000;
	if(u == "week") return big 604800000000000;
	return big 0;
}

tdroundto(x: big, inc: big, mode: string): big
{
	if(inc <= big 0)
		return x;
	q := x / inc;
	r := x - q * inc;
	if(r == big 0)
		return x;
	neg := x < big 0;
	ar := r;
	if(ar < big 0)
		ar = -ar;
	up := 0;
	if(mode == "ceil")
		up = !neg;
	else if(mode == "floor")
		up = neg;
	else if(mode == "trunc")
		up = 0;
	else if(mode == "expand")
		up = 1;
	else if(mode == "halfCeil")
		up = (big 2 * ar > inc) || (big 2 * ar == inc && !neg);
	else if(mode == "halfFloor")
		up = (big 2 * ar > inc) || (big 2 * ar == inc && neg);
	else if(mode == "halfTrunc")
		up = big 2 * ar > inc;
	else if(mode == "halfEven"){
		if(big 2 * ar > inc)
			up = 1;
		else if(big 2 * ar == inc){
			qq := q;
			if(neg)
				qq = -q;
			up = (qq % big 2) != big 0;
		}
	}else
		up = big 2 * ar >= inc;
	if(up){
		if(neg)
			q = q - big 1;
		else
			q = q + big 1;
	}
	return q * inc;
}

tdroundtoap(x: big, inc: big, mode: string): big
{
	if(inc <= big 0)
		return x;
	q := tfloorb(x, inc);
	r := x - q * inc;
	if(r == big 0)
		return x;
	neg := x < big 0;
	up := 0;
	if(mode == "ceil")
		up = 1;
	else if(mode == "floor")
		up = 0;
	else if(mode == "trunc")
		up = 0;
	else if(mode == "expand")
		up = 1;
	else if(mode == "halfCeil")
		up = big 2 * r >= inc;
	else if(mode == "halfFloor")
		up = big 2 * r > inc;
	else if(mode == "halfTrunc")
		up = big 2 * r > inc;
	else if(mode == "halfEven"){
		if(big 2 * r > inc)
			up = 1;
		else if(big 2 * r == inc)
			up = (q % big 2) != big 0;
	}else
		up = big 2 * r >= inc;
	if(up != 0)
		return (q + big 1) * inc;
	return q * inc;
}

tdautolargest(largest: string, smallest: string, dflt: string): string
{
	if(largest != "auto")
		return largest;
	if(tdunitrank(smallest) > tdunitrank(dflt))
		return smallest;
	return dflt;
}

tdroundarg(v: JsRead->V): JsRead->V
{
	if(v.tag == JsRead->VUNDEF)
		typethrow("options is required");
	if(v.tag != JsRead->VSTR)
		return v;
	no := ref JsRead->Obj;
	no.nkind = OK_PLAIN;
	no.nullproto = 1;
	setplain(no, "smallestUnit", v);
	return mkobj(no);
}

tdobjopts(opts: JsRead->V)
{
	if(opts.tag == JsRead->VOBJ && opts.o.nkind == OK_SYMBOL)
		typethrow("options must be an object");
	if(opts.tag == JsRead->VUNDEF || opts.tag == JsRead->VOBJ ||
	   opts.tag == JsRead->VFUNC || opts.tag == VNATIVE)
		return;
	typethrow("options must be an object");
}

tdroundopts(opts: JsRead->V)
{
	if(opts.tag == JsRead->VUNDEF)
		return;
	if(opts.tag == JsRead->VOBJ && opts.o.nkind == OK_SYMBOL)
		typethrow("options must be an object");
	if(opts.tag == JsRead->VOBJ || opts.tag == JsRead->VFUNC ||
	   opts.tag == VNATIVE)
		return;
	typethrow("options must be an object");
}

tdoptstr(opts: JsRead->V, name: string, dflt: string): string
{
	tdobjopts(opts);
	if(opts.tag == JsRead->VOBJ){
		v := getprop(opts, name);
		if(v.tag == JsRead->VUNDEF)
			return dflt;
		if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
			typethrow(name + " cannot convert to a string");
		sv := strval(toprim(curg, currr, v, "string"));
		if(name == "roundingMode"){
			if(sv != "ceil" && sv != "floor" && sv != "trunc" &&
			   sv != "expand" && sv != "halfExpand" && sv != "halfCeil" &&
			   sv != "halfFloor" && sv != "halfTrunc" && sv != "halfEven")
				errthrow(E_RANGE, "invalid roundingMode");
			return sv;
		}
		if(name == "overflow"){
			if(sv != "constrain" && sv != "reject")
				errthrow(E_RANGE, "invalid overflow");
			return sv;
		}
		if(name == "disambiguation"){
			if(sv != "compatible" && sv != "earlier" &&
			   sv != "later" && sv != "reject")
				errthrow(E_RANGE, "invalid disambiguation");
			return sv;
		}
		if(name == "offset"){
			if(sv != "prefer" && sv != "use" &&
			   sv != "ignore" && sv != "reject")
				errthrow(E_RANGE, "invalid offset option");
			return sv;
		}
		return sv;
	}
	return dflt;
}

tdcheckinc(inc: int, u: string): int
{
	if(inc < 1 || inc > 1000000000)
		errthrow(E_RANGE, "invalid roundingIncrement");
	max := 0;
	if(u == "hour") max = 24;
	else if(u == "minute") max = 60;
	else if(u == "second") max = 60;
	else if(u == "millisecond") max = 1000;
	else if(u == "microsecond") max = 1000;
	else if(u == "nanosecond") max = 1000;
	else max = 0;
	if(max == 0)
		return inc;
	if(inc >= max || max % inc != 0)
		errthrow(E_RANGE, "invalid roundingIncrement");
	return inc;
}

tdcheckincday(inc: int, u: string): int
{
	if(inc < 1 || inc > 1000000000)
		errthrow(E_RANGE, "invalid roundingIncrement");
	un := tdunitns(u);
	if(un <= big 0 || un > big 86400000000000)
		errthrow(E_RANGE, "invalid roundingIncrement");
	maxd := big 86400000000000 / un;
	if(big inc > maxd || maxd % big inc != big 0)
		errthrow(E_RANGE, "invalid roundingIncrement");
	return inc;
}

tdoptinc(opts: JsRead->V): int
{
	tdobjopts(opts);
	if(opts.tag == JsRead->VOBJ){
		v := getprop(opts, "roundingIncrement");
		if(v.tag != JsRead->VUNDEF){
			x := tdint(v);
			if(x < 1 || x > 1000000000)
				errthrow(E_RANGE, "invalid roundingIncrement");
			return x;
		}
	}
	return 1;
}

# total of a duration in units of unitns, without overflowing 64-bit ns
tdtotunits(r: ref Dur, unitns: big): real
{
	whole: big = big 0;
	frac: big = big 0;
	ovf := 0;
	fns := array[7] of big;
	fns[0] = big 86400000000000;
	fns[1] = big 3600000000000;
	fns[2] = big 60000000000;
	fns[3] = big 1000000000;
	fns[4] = big 1000000;
	fns[5] = big 1000;
	fns[6] = big 1;
	vals := array[7] of big;
	vals[0]=r.d; vals[1]=r.h; vals[2]=r.mi; vals[3]=r.s;
	vals[4]=r.ms; vals[5]=r.us; vals[6]=r.ns;
	for(i := 0; i < 7; i++){
		if(vals[i] == big 0)
			continue;
		f := fns[i];
		av := vals[i];
		if(av < big 0)
			av = -av;
		if(av > big 9223372036854775807 / f)
			ovf = 1;
		if(f >= unitns && f % unitns == big 0)
			whole += vals[i] * (f / unitns);
		else
			frac += vals[i] * f;
	}
	if(ovf != 0){
		tot: real = 0.0;
		for(i = 0; i < 7; i++)
			if(vals[i] != big 0)
				tot += real vals[i] *
					(real fns[i] / real unitns);
		return tot;
	}
	whole += frac / unitns;
	frac = frac % unitns;
	return real whole + real frac / real unitns;
}

tddurns(r: ref Dur): big
{
	return big r.d * big 86400000000000 +
		big r.h * big 3600000000000 + big r.mi * big 60000000000 +
		big r.s * big 1000000000 + big r.ms * big 1000000 +
		big r.us * big 1000 + r.ns;
}

tdnegmode(m: string): string
{
	if(m == "ceil")
		return "floor";
	if(m == "floor")
		return "ceil";
	if(m == "halfCeil")
		return "halfFloor";
	if(m == "halfFloor")
		return "halfCeil";
	return m;
}

tdnegv(v: JsRead->V): JsRead->V
{
	if(v.tag != JsRead->VOBJ || v.o.cls != TD_DURATION)
		return v;
	r := tdreaddur(v);
	r.y = -r.y; r.mo = -r.mo; r.w = -r.w; r.d = -r.d;
	r.h = -r.h; r.mi = -r.mi; r.s = -r.s;
	r.ms = -r.ms; r.us = -r.us; r.ns = -r.ns;
	return tdmkdur(r);
}

tdmkdurns(x: big, largest: int, smallest: int): ref Dur
{
	r := ref Dur;
	sg := 1;
	if(x < big 0){
		sg = -1;
		x = -x;
	}
	units := array[7] of { "day", "hour", "minute", "second",
		"millisecond", "microsecond", "nanosecond" };
	ranks := array[7] of { 7, 6, 5, 4, 3, 2, 1 };
	vals := array[7] of big;
	for(i := 0; i < 7; i++){
		if(ranks[i] > largest || ranks[i] < smallest)
			vals[i] = big 0;
		else{
			u := tdunitns(units[i]);
			vals[i] = x / u;
			x = x - vals[i] * u;
		}
	}
	r.d = tfdurfp(big sg * vals[0]);
	r.h = tfdurfp(big sg * vals[1]);
	r.mi = tfdurfp(big sg * vals[2]);
	r.s = tfdurfp(big sg * vals[3]);
	r.ms = tfdurfp(big sg * vals[4]);
	r.us = tfdurfp(big sg * vals[5]);
	r.ns = tfdurfp(big sg * vals[6]);
	return r;
}

tdroundrealf(x: real, inc: real, mode: string): real
{
	if(inc <= 0.0)
		return x;
	n := truncr(x / inc);
	r := x - real n * inc;
	if(r == 0.0)
		return x;
	neg := x < 0.0;
	ar := r;
	if(ar < 0.0)
		ar = -ar;
	up := 0;
	if(mode == "ceil")
		up = !neg;
	else if(mode == "floor")
		up = neg;
	else if(mode == "trunc")
		up = 0;
	else if(mode == "expand")
		up = 1;
	else if(mode == "halfCeil")
		up = (2.0 * ar > inc) || (2.0 * ar == inc && !neg);
	else if(mode == "halfFloor")
		up = (2.0 * ar > inc) || (2.0 * ar == inc && neg);
	else if(mode == "halfTrunc")
		up = 2.0 * ar > inc;
	else if(mode == "halfEven"){
		if(2.0 * ar > inc)
			up = 1;
		else if(2.0 * ar == inc){
			nn := n;
			if(neg)
				nn = -n;
			up = (nn % 2) != 0;
		}
	}else
		up = 2.0 * ar >= inc;
	if(up){
		if(neg)
			n = n - 1;
		else
			n = n + 1;
	}
	return real n * inc;
}

tdcaladdiso0(cal: string, y: int, m: int, d: int,
             years: int, months: int): (int, int, int)
{
	old := tdreject;
	tdreject = 0;
	(iy, im, id) := tdcaladdiso(cal, y, m, d, years, months);
	tdreject = old;
	return (iy, im, id);
}

tdrounddate(a: ref JsRead->Obj, b: ref JsRead->Obj, largest: string,
            smallest: string, inc: int, mode: string): JsRead->V
{
	d1 := daysfrom(a.ty, a.tm, a.td);
	d2 := daysfrom(b.ty, b.tm, b.td);
	total := 0.0;
	r := ref Dur;
	if(smallest == "day"){
		total = real (d2 - d1);
		total = tdroundrealf(total, real inc, mode);
		r.d = big trealint(total);
		return tdmkdur(r);
	}
	if(smallest == "week"){
		total = real (d2 - d1) / 7.0;
		total = tdroundrealf(total, real inc, mode);
		r.w = big trealint(total);
		return tdmkdur(r);
	}
	cal := tdcalv(a);
	isreal := tdcalreal(cal);
	ay := a.ty; am := a.tm; ad := a.td;
	if(isreal == 1)
		(ay, am, ad) = tdi2c(cal, ay, am, ad);
	dv := tddate_until(a, b, largest);
	dd := tdreaddur(dv);
	ly := int dd.y;
	lmo := int dd.mo;
	sgn := 1;
	if(d2 < d1)
		sgn = -1;
	(biy, bim, bid) := tdcaladdiso0(cal, ay, am, ad, ly, lmo);
	cy := biy; cm := bim; cd := bid;
	if(isreal == 1)
		(cy, cm, cd) = tdi2c(cal, biy, bim, bid);
	r1 := ly;
	if(smallest == "month")
		r1 = tdmindex(cal, cy, cm) - tdmindex(cal, ay, am);
	r1 = (r1 / inc) * inc;
	s1y: int; s1m: int; s1d: int;
	s2y: int; s2m: int; s2d: int;
	if(smallest == "year"){
		(s1y, s1m, s1d) = tdcaladdiso0(cal, ay, am, ad, r1, 0);
		(s2y, s2m, s2d) = tdcaladdiso0(cal, ay, am, ad,
			r1 + sgn * inc, 0);
	}else{
		(s1y, s1m, s1d) = tdcaladdiso0(cal, ay, am, ad, 0, r1);
		(s2y, s2m, s2d) = tdcaladdiso0(cal, ay, am, ad, 0,
			r1 + sgn * inc);
	}
	e1 := daysfrom(s1y, s1m, s1d);
	e2 := daysfrom(s2y, s2m, s2d);
	prog := 0.0;
	if(e2 != e1)
		prog = real (d2 - e1) / real (e2 - e1);
	total = real r1 + real sgn * prog * real inc;
	total = tdroundrealf(total, real inc, mode);
	n := trealint(total);
	if(smallest == "year")
		r.y = big n;
	else{
		if(largest == "year"){
			mpy := tdcalmonthsy(cal, ay);
			r.y = big (n / mpy);
			r.mo = big (n % mpy);
		}else
			r.mo = big n;
	}
	return tdmkdur(r);
}

# epoch nanoseconds of a local datetime in a time zone
tdzdt_ep(zone: string, day: int, h: int, mi: int, se: int,
         ms: int, us: int, ns: int): big
{
	(sec, nsec) := tdmkep(day, h, mi, se, ms, us, ns, 0);
	(esec, eoff) := tzutc(zone, sec);
	return esec * big 1000000000 + big nsec;
}

tdzdt_adddur(cal: string, sy: int, sm: int, sd: int,
             years: int, months: int, weeks: int, days: int): (int, int, int)
{
	(iy, im, id) := tdcaladdiso0(cal, sy, sm, sd, years, months);
	dd := daysfrom(iy, im, id) + 7 * weeks + days;
	return civilfrom(dd);
}

# DifferenceZonedDateTime: the date part is decomposed between the local
# start date and a day-corrected end date, and the remainder is exact
# elapsed nanoseconds.
tdzdt_diff(ns1: big, ns2: big, zone: string, cal: string, largest: string,
           sy: int, sm: int, sd: int,
           ey: int, em: int, ed: int,
           sth: int, stmi: int, stse: int,
           stms: int, stus: int, stnsp: int,
           eth: int, etmi: int, etse: int,
           etms: int, etusp: int, etnsp: int): (ref Dur, big)
{
	rr := ref Dur;
	if(ns1 == ns2)
		return (rr, big 0);
	eda := daysfrom(ey, em, ed);
	sda := daysfrom(sy, sm, sd);
	if(sda == eda)
		return (rr, ns2 - ns1);
	sgn := -1;
	if(ns2 - ns1 < big 0)
		sgn = 1;
	maxdc := 1;
	if(sgn == -1)
		maxdc = 2;
	dc := 0;
	stod := big (sth * 3600 + stmi * 60 + stse) * big 1000000000 +
		big (stms * 1000000 + stus * 1000 + stnsp);
	etod := big (eth * 3600 + etmi * 60 + etse) * big 1000000000 +
		big (etms * 1000000 + etusp * 1000 + etnsp);
	wall := etod - stod;
	if((wall > big 0 && sgn == 1) || (wall < big 0 && sgn == -1))
		dc = 1;
	idY: int;
	idM: int;
	idD: int;
	rem := big 0;
	for(guard := 0; guard <= maxdc; guard++){
		dd := eda + dc * sgn;
		(idY, idM, idD) = civilfrom(dd);
		ins := tdzdt_ep(zone, dd, sth, stmi, stse,
			stms, stus, stnsp);
		rem = ns2 - ins;
		if(rem == big 0 || ((rem < big 0) != (sgn < 0)))
			break;
		dc++;
	}
	pa := tdnew(TD_PDATE);
	pa.ty = sy; pa.tm = sm; pa.td = sd; pa.boxed = cal;
	pb := tdnew(TD_PDATE);
	pb.ty = idY; pb.tm = idM; pb.td = idD; pb.boxed = cal;
	dl := largest;
	if(tdunitrank(dl) < 7)
		dl = "day";
	dv := tddate_until(pa, pb, dl);
	ddr := tdreaddur(dv);
	return (ddr, rem);
}

# RoundRelativeDuration over a zone: calendar units use epoch-nanosecond
# nudge windows; time units use NudgeToZonedTime and the real day length.
tddiffzdtz(a0: ref JsRead->Obj, b0: ref JsRead->Obj,
           largest: string, smallest: string, inc: int,
           mode: string): JsRead->V
{
	cal := tdcalv(a0);
	if(cal != tdcalv(b0))
		errthrow(E_RANGE, "calendars must match");
	zone := a0.tstr;
	ns1 := a0.tsec * big 1000000000 + big a0.tnsec;
	ns2 := b0.tsec * big 1000000000 + big b0.tnsec;
	(dr, rem) := tdzdt_diff(ns1, ns2, zone, cal, largest,
		a0.ty, a0.tm, a0.td, b0.ty, b0.tm, b0.td,
		a0.th, a0.tmi, a0.ts, a0.tms, a0.tus, a0.tns,
		b0.th, b0.tmi, b0.ts, b0.tms, b0.tus, b0.tns);
	s := 1;
	if(ns2 - ns1 < big 0)
		s = -1;
	sr := tdunitrank(smallest);
	r := ref Dur;
	if(smallest == "nanosecond" && inc == 1){
		r.y = dr.y; r.mo = dr.mo;
		r.w = dr.w; r.d = dr.d;
		sge := 1;
		ve := rem;
		if(ve < big 0){
			sge = -1;
			ve = -ve;
		}
		r.h = big (sge * int (ve / big 3600000000000));
		ve = ve - big (int (ve / big 3600000000000)) *
			big 3600000000000;
		r.mi = big (sge * int (ve / big 60000000000));
		ve = ve - big (int (ve / big 60000000000)) *
			big 60000000000;
		r.s = big (sge * int (ve / big 1000000000));
		ve = ve - big (int (ve / big 1000000000)) *
			big 1000000000;
		r.ms = big (sge * int (ve / big 1000000));
		ve = ve - big (int (ve / big 1000000)) * big 1000000;
		r.us = big (sge * int (ve / big 1000));
		r.ns = big (sge * int (ve - big (int (ve / big 1000)) *
			big 1000));
		return tdmkdur(r);
	}
	if(sr >= 7){
		y := int dr.y; mo := int dr.mo;
		w := int dr.w; dd := int dr.d;
		r1: int;
		sy1: int = 0; sm1: int = 0; sw1: int = 0; sd1: int = 0;
		sy2: int = 0; sm2: int = 0; sw2: int = 0; sd2: int = 0;
		if(sr == 10){
			r1 = (y / inc) * inc;
			sy1 = r1;
			sy2 = r1 + s * inc;
		}else if(sr == 9){
			r1 = (mo / inc) * inc;
			sy1 = y; sm1 = r1;
			sy2 = y; sm2 = r1 + s * inc;
		}else if(sr == 8){
			r1 = (w / inc) * inc;
			sy1 = y; sm1 = mo; sw1 = r1;
			sy2 = y; sm2 = mo; sw2 = r1 + s * inc;
		}else{
			r1 = (dd / inc) * inc;
			sy1 = y; sm1 = mo; sw1 = w; sd1 = r1;
			sy2 = y; sm2 = mo; sw2 = w;
			sd2 = r1 + s * inc;
		}
		e1: big = ns1;
		e2: big = ns1;
		if(r1 != 0){
			(b1y, b1m, b1d) := tdzdt_adddur(cal, a0.ty,
				a0.tm, a0.td, sy1, sm1, sw1, sd1);
			e1 = tdzdt_ep(zone, daysfrom(b1y, b1m, b1d),
				a0.th, a0.tmi, a0.ts, a0.tms, a0.tus,
				a0.tns);
		}
		(b2y, b2m, b2d) := tdzdt_adddur(cal, a0.ty, a0.tm,
			a0.td, sy2, sm2, sw2, sd2);
		e2 = tdzdt_ep(zone, daysfrom(b2y, b2m, b2d),
			a0.th, a0.tmi, a0.ts, a0.tms, a0.tus, a0.tns);
		prog := 0.0;
		if(e2 != e1)
			prog = real (ns2 - e1) / real (e2 - e1);
		val := real r1 + real s * prog * real inc;
		rv := tdroundrealf(val, real inc, mode);
		n := trealint(rv);
		absn := n;
		if(absn < 0)
			absn = -absn;
		absr := r1;
		if(absr < 0)
			absr = -absr;
		if(absn > absr){
			r.y = big sy2; r.mo = big sm2;
			r.w = big sw2; r.d = big sd2;
		}else{
			r.y = big sy1; r.mo = big sm1;
			r.w = big sw1; r.d = big sd1;
		}
	}else{
		y := int dr.y; mo := int dr.mo;
		w := int dr.w; dd := int dr.d;
		(biy, bim, bid) := tdzdt_adddur(cal, a0.ty, a0.tm,
			a0.td, y, mo, w, dd);
		baseday := daysfrom(biy, bim, bid);
		ins := tdzdt_ep(zone, baseday, a0.th, a0.tmi, a0.ts,
			a0.tms, a0.tus, a0.tns);
		ens := tdzdt_ep(zone, baseday + s, a0.th, a0.tmi,
			a0.ts, a0.tms, a0.tus, a0.tns);
		span := ens - ins;
		rt := tdroundto(rem, tdunitns(smallest) * big inc, mode);
		beyond := rt - span;
		if((s > 0 && beyond >= big 0) ||
		   (s < 0 && beyond <= big 0)){
			dd = dd + s;
			rt = tdroundto(beyond, tdunitns(smallest) * big inc,
				mode);
		}
		r.y = big y; r.mo = big mo; r.w = big w; r.d = big dd;
		sg := 1;
		v := rt;
		if(v < big 0){
			sg = -1;
			v = -v;
		}
		r.h = big (sg * int (v / big 3600000000000));
		v = v - big (int (v / big 3600000000000)) *
			big 3600000000000;
		r.mi = big (sg * int (v / big 60000000000));
		v = v - big (int (v / big 60000000000)) * big 60000000000;
		r.s = big (sg * int (v / big 1000000000));
		v = v - big (int (v / big 1000000000)) * big 1000000000;
		r.ms = big (sg * int (v / big 1000000));
		v = v - big (int (v / big 1000000)) * big 1000000;
		r.us = big (sg * int (v / big 1000));
		r.ns = big (sg * int (v - big (int (v / big 1000)) *
			big 1000));
	}
	return tdmkdur(r);
}

# zone-aware difference for ZonedDateTime when the largest unit is a day
# or larger: the date part is measured in local time, the remainder in
# exact time, which is what makes 23/25-hour days come out right.
tddiffzdt(a0: ref JsRead->Obj, b0: ref JsRead->Obj,
          largest: string, smallest: string, inc: int,
          mode: string): JsRead->V
{
	en1 := a0.tsec * big 1000000000 + big a0.tnsec;
	en2 := b0.tsec * big 1000000000 + big b0.tnsec;
	neg := 0;
	a := a0;
	b := b0;
	if(en2 < en1){
		neg = 1;
		a = b0;
		b = a0;
		tmp := en1;
		en1 = en2;
		en2 = tmp;
	}
	zone := b.tstr;
	daylen := big 86400000000000;
	td := daysfrom(b.ty, b.tm, b.td);
	ad := daysfrom(a.ty, a.tm, a.td);
	ly := 0; lm := 0; lw := 0; ld := 0;
	remns: big = big 0;
	mlen := 30;
	my := a.ty; mm := a.tm;
	md := mode;
	if(neg != 0){
		if(mode == "ceil")
			md = "floor";
		else if(mode == "floor")
			md = "ceil";
		else if(mode == "halfCeil")
			md = "halfFloor";
		else if(mode == "halfFloor")
			md = "halfCeil";
	}
	for(guard := 0; guard < 4; guard++){
		(tdy, tdm, tdd) := civilfrom(td);
		if(largest == "year" || largest == "month"){
			m0 := (tdy * 12 + tdm) - (a.ty * 12 + a.tm);
			(iy, im, idd) := tdaddmonths(a.ty, a.tm, a.td, m0);
			if(daysfrom(iy, im, idd) > td){
				m0--;
				(iy, im, idd) = tdaddmonths(a.ty, a.tm,
					a.td, m0);
			}
			dd := td - daysfrom(iy, im, idd);
			if(largest == "year"){
				ly = m0 / 12;
				lm = m0 % 12;
			}else{
				ly = 0;
				lm = m0;
			}
			lw = 0;
			ld = dd;
			my = iy; mm = im;
		}else if(largest == "week"){
			dd := td - ad;
			ly = 0; lm = 0;
			lw = dd / 7;
			ld = dd % 7;
			my = tdy; mm = tdm;
		}else{
			ly = 0; lm = 0; lw = 0;
			ld = td - ad;
			my = tdy; mm = tdm;
		}
		(lsec, lns) := tdmkep(td, a.th, a.tmi, a.ts, a.tms,
			a.tus, a.tns, 0);
		(isec, insec) := tzutc(zone, lsec);
		ien := isec * big 1000000000 + big lns;
		remns = en2 - ien;
		if(remns >= big 0)
			break;
		td--;
	}
	# exact length of the local day the remainder belongs to
	(dsec1, dns1) := tdmkep(td, 0, 0, 0, 0, 0, 0, 0);
	(ds, dn) := tzutc(zone, dsec1);
	(dsec2, dns2) := tdmkep(td + 1, 0, 0, 0, 0, 0, 0, 0);
	(de, dn2) := tzutc(zone, dsec2);
	dlen := (de * big 1000000000 + big dn2) -
		(ds * big 1000000000 + big dn);
	if(dlen <= big 0)
		dlen = daylen;
	sr := tdunitrank(smallest);
	if(sr == 10){
		val := (real (ly * 12 + lm) +
			(real ld + real remns / real dlen) /
			real tddim(my, mm)) / 12.0;
		rv := tdroundrealf(val, real inc, md);
		ly = int rv;
		lm = 0; lw = 0; ld = 0;
		remns = big 0;
	}else if(sr == 9){
		val := real (ly * 12 + lm) +
			(real ld + real remns / real dlen) /
			real tddim(my, mm);
		rv := tdroundrealf(val, real inc, md);
		nm := int rv;
		if(largest == "year"){
			ly = nm / 12;
			lm = nm % 12;
		}else{
			ly = 0;
			lm = nm;
		}
		lw = 0; ld = 0;
		remns = big 0;
	}else if(sr == 8){
		val := (real (lw * 7 + ld) +
			real remns / real dlen) / 7.0;
		rv := tdroundrealf(val, real inc, md);
		lw = int rv;
		ld = 0;
		remns = big 0;
	}else if(sr == 7){
		val := real (lw * 7 + ld) +
			real remns / real dlen;
		rv := tdroundrealf(val, real inc, md);
		nd := int rv;
		if(largest == "week"){
			lw = nd / 7;
			ld = nd % 7;
		}else{
			lw = 0;
			ld = nd;
		}
		remns = big 0;
	}else{
		remns = tdroundto(remns, tdunitns(smallest) * big inc, md);
	}
	r := ref Dur;
	r.y = big ly;
	r.mo = big lm;
	r.w = big lw;
	r.d = big ld;
	r.h = big (int (remns / big 3600000000000));
	remns = remns - r.h * big 3600000000000;
	r.mi = big (int (remns / big 60000000000));
	remns = remns - r.mi * big 60000000000;
	r.s = big (int (remns / big 1000000000));
	remns = remns - r.s * big 1000000000;
	r.ms = big (int (remns / big 1000000));
	remns = remns - r.ms * big 1000000;
	r.us = big (int (remns / big 1000));
	r.ns = remns % big 1000;
	if(neg != 0){
		r.y = -r.y; r.mo = -r.mo; r.w = -r.w; r.d = -r.d;
		r.h = -r.h; r.mi = -r.mi; r.s = -r.s;
		r.ms = -r.ms; r.us = -r.us; r.ns = -r.ns;
	}
	return tdmkdur(r);
}

# exact-time difference for ZonedDateTime until/since (hour and smaller)
tddiffzdtns(a: ref JsRead->Obj, b: ref JsRead->Obj,
            largest: string, smallest: string, inc: int,
            mode: string): JsRead->V
{
	en1 := a.tsec * big 1000000000 + big a.tnsec;
	en2 := b.tsec * big 1000000000 + big b.tnsec;
	tot := en2 - en1;
	tot = tdroundto(tot, tdunitns(smallest) * big inc, mode);
	return tdmkdur(tdmkdurns(tot, tdunitrank(largest),
		tdunitrank(smallest)));
}

tdroundsecs(sec: big, nsec: int, unit: big, mode: string): big
{
	if(unit <= big 0)
		return sec;
	q := tfloorb(sec, unit);
	rem := sec - q * unit;
	frac := rem * big 1000000000 + big nsec;
	total := unit * big 1000000000;
	up := 0;
	if(mode == "ceil")
		up = frac != big 0;
	else if(mode == "floor")
		up = 0;
	else if(mode == "trunc")
		up = sec < big 0 && frac != big 0;
	else if(mode == "expand")
		up = sec >= big 0 && frac != big 0;
	else if(mode == "halfCeil")
		up = big 2 * frac >= total;
	else if(mode == "halfFloor")
		up = big 2 * frac > total;
	else if(mode == "halfTrunc"){
		if(big 2 * frac > total)
			up = 1;
		else if(big 2 * frac == total)
			up = sec < big 0;
	}else if(mode == "halfEven"){
		if(big 2 * frac > total)
			up = 1;
		else if(big 2 * frac == total){
			qq := q;
			if(qq < big 0)
				qq = -qq;
			up = (qq % big 2) != big 0;
		}
	}else{
		if(big 2 * frac > total)
			up = 1;
		else if(big 2 * frac == total)
			up = sec >= big 0;
	}
	return (q + big up) * unit;
}

# RoundNumberToIncrementAsIfPositive: used by the .round() methods
tdroundsecsap(sec: big, nsec: int, unit: big, mode: string): big
{
	if(unit <= big 0)
		return sec;
	q := tfloorb(sec, unit);
	rem := sec - q * unit;
	frac := rem * big 1000000000 + big nsec;
	total := unit * big 1000000000;
	up := 0;
	if(mode == "ceil" || mode == "expand")
		up = frac != big 0;
	else if(mode == "floor" || mode == "trunc")
		up = 0;
	else if(mode == "halfCeil")
		up = big 2 * frac >= total;
	else if(mode == "halfFloor")
		up = big 2 * frac > total;
	else if(mode == "halfTrunc"){
		if(big 2 * frac > total)
			up = 1;
	}else if(mode == "halfEven"){
		if(big 2 * frac > total)
			up = 1;
		else if(big 2 * frac == total){
			qq := q;
			if(qq < big 0)
				qq = -qq;
			up = (qq % big 2) != big 0;
		}
	}else{
		if(big 2 * frac >= total)
			up = 1;
	}
	return (q + big up) * unit;
}

tdmkdursec(sec: big, nsec: int, lr: int, sr: int): ref Dur
{
	r := ref Dur;
	sg := 1;
	x := sec;
	n := nsec;
	if(x < big 0 || (x == big 0 && n < 0)){
		sg = -1;
		x = -x;
		n = -n;
	}
	if(n < 0){
		x = x - big 1;
		n = n + 1000000000;
	}
	if(n >= 1000000000){
		x = x + big 1;
		n = n - 1000000000;
	}
	days := x / big 86400;
	rem := x - days * big 86400;
	h := rem / big 3600;
	rem = rem - h * big 3600;
	mi := rem / big 60;
	se := rem - mi * big 60;
	if(lr >= 7)
		r.d = big (sg * int days);
	else
		h = h + days * big 24;
	if(lr >= 6)
		r.h = big (sg * int h);
	else
		mi = mi + h * big 60;
	if(lr >= 5)
		r.mi = big (sg * int mi);
	else
		se = se + mi * big 60;
	if(lr >= 4)
		r.s = big (sg * int se);
	if(lr >= 3)
		r.ms = big (sg * (n / 1000000));
	if(lr >= 2)
		r.us = big (sg * ((n / 1000) % 1000));
	if(lr >= 1)
		r.ns = big (sg * (n % 1000));
	return r;
}

tdvalidinstant(ep: big): big
{
	sec := tfloorb(ep, big 1000000000);
	tdvalidsec(sec);
	return ep;
}

# integer-valued real to big (Date time values exceed 32-bit int)
real2big(r: real): big
{
	neg := 0;
	if(r < 0.0){
		neg = 1;
		r = -r;
	}
	s := sys->sprint("%.0f", r);
	v := big 0;
	for(i := 0; i < len s; i++){
		c := s[i];
		if(c < '0' || c > '9')
			continue;
		v = v * big 10 + big int (c - '0');
	}
	if(neg != 0)
		return -v;
	return v;
}

tdbig2ep(ns: big): (big, int)
{
	sec := tfloorb(ns, big 1000000000);
	return (sec, int (ns - sec * big 1000000000));
}

# ---- wide BigInts ------------------------------------------------------
# Values outside signed 64-bit are kept sign-magnitude in two base-1e18
# limbs (up to 1e36), enough for Temporal's +-8.64e21 nanosecond range.

WBASE: con big 1000000000000000000;

wbnorm(g: ref JsRead->Big): ref JsRead->Big
{
	lo := big 0;
	hi := big 0;
	if(g.nlimb > 0)
		lo = g.limbs[0];
	if(g.nlimb > 1)
		hi = g.limbs[1];
	if(lo >= WBASE){
		hi += lo / WBASE;
		lo = lo % WBASE;
	}
	if(lo < big 0){
		hi--;
		lo += WBASE;
	}
	limbs := array[2] of big;
	limbs[0] = lo;
	limbs[1] = hi;
	g.limbs = limbs;
	g.nlimb = 2;
	if(lo == big 0 && hi == big 0)
		g.neg = 0;
	return g;
}

wbmk(neg: int, lo: big, hi: big): ref JsRead->Big
{
	g := ref JsRead->Big;
	g.w = 1;
	g.neg = neg;
	limbs := array[2] of big;
	limbs[0] = lo;
	limbs[1] = hi;
	g.limbs = limbs;
	g.nlimb = 2;
	return wbnorm(g);
}

wbfrombig(x: big): ref JsRead->Big
{
	neg := 0;
	m := x;
	if(m < big 0){
		neg = 1;
		m = -m;
	}
	return wbmk(neg, m % WBASE, m / WBASE);
}

# (sec, nsec) with nsec in [0, 1e9) to a wide value
wbfromep(sec: big, nsec: int): ref JsRead->Big
{
	neg := 0;
	if(sec < big 0){
		neg = 1;
		q := (-sec) / big 1000000000;
		r := (-sec) % big 1000000000;
		lo := r * big 1000000000 - big nsec;
		hi := q;
		if(lo < big 0){
			lo += WBASE;
			hi -= big 1;
		}
		return wbmk(neg, lo, hi);
	}
	q := sec / big 1000000000;
	r := sec % big 1000000000;
	lo := r * big 1000000000 + big nsec;
	hi := q;
	if(lo >= WBASE){
		lo -= WBASE;
		hi += big 1;
	}
	return wbmk(neg, lo, hi);
}

wb2ep(g: ref JsRead->Big): (big, int)
{
	lo := g.limbs[0];
	hi := g.limbs[1];
	if(hi < big 0)
		hi = big 0;
	q := hi * big 1000000000 + lo / big 1000000000;
	r := lo % big 1000000000;
	if(g.neg == 0)
		return (q, int r);
	if(r == big 0)
		return (-q, 0);
	return (-q - big 1, int (big 1000000000 - r));
}

wbstr(g: ref JsRead->Big): string
{
	lo := g.limbs[0];
	hi := g.limbs[1];
	out := "";
	if(hi != big 0){
		out = sys->sprint("%bd", hi);
		ls := sys->sprint("%bd", lo);
		while(len ls < 18)
			ls = "0" + ls;
		out += ls;
	}else
		out = sys->sprint("%bd", lo);
	if(g.neg != 0 && out != "0")
		return "-" + out;
	return out;
}

# ToBigInt for Temporal constructors: BigInt, Boolean and String are accepted
# (numbers are not), matching the abstract operation.
tdtobig(v: JsRead->V): JsRead->V
{
	if(v.tag == JsRead->VBIG)
		return v;
	if(v.tag == JsRead->VBOOL)
		return mkbig(big v.b);
	if(v.tag == JsRead->VSTR)
		return strbigv(v.s);
	typethrow("cannot convert value to a BigInt");
	return mkbig(big 0);
}

v2ep(v: JsRead->V): (big, int)
{
	if(v.g != nil && v.g.w != 0)
		return wb2ep(v.g);
	return tdbig2ep(v.bigv);
}

wbmkep(sec: big, nsec: int): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VBIG;
	if(sec <= big 9223372036 && sec >= -big 9223372036){
		v.bigv = sec * big 1000000000 + big nsec;
		return v;
	}
	v.bigv = big 0;
	v.g = wbfromep(sec, nsec);
	return v;
}

wbcmpmag(a: ref JsRead->Big, b: ref JsRead->Big): int
{
	if(a.limbs[1] < b.limbs[1])
		return -1;
	if(a.limbs[1] > b.limbs[1])
		return 1;
	if(a.limbs[0] < b.limbs[0])
		return -1;
	if(a.limbs[0] > b.limbs[0])
		return 1;
	return 0;
}

wbcmp(a: ref JsRead->Big, b: ref JsRead->Big): int
{
	if(a.neg != b.neg){
		if(a.neg != 0)
			return -1;
		return 1;
	}
	c := wbcmpmag(a, b);
	if(a.neg != 0)
		return -c;
	return c;
}

wbadd(a: ref JsRead->Big, b: ref JsRead->Big,
      sub: int): ref JsRead->Big
{
	an := a.neg;
	bn := b.neg;
	if(sub != 0)
		bn = 1 - bn;
	if(an == bn){
		lo := a.limbs[0] + b.limbs[0];
		hi := a.limbs[1] + b.limbs[1];
		return wbmk(an, lo, hi);
	}
	# differing signs: subtract the smaller magnitude from the larger
	if(wbcmpmag(a, b) >= 0)
		return wbmk(an, a.limbs[0] - b.limbs[0],
			a.limbs[1] - b.limbs[1]);
	return wbmk(bn, b.limbs[0] - a.limbs[0],
		b.limbs[1] - a.limbs[1]);
}

# narrow view of a wide value when it fits, else the truncated int64
# split a wide value into base-1e9 limbs (a2,a1,a0)
wblimbs9(g: ref JsRead->Big): (big, big, big)
{
	lo := g.limbs[0];
	hi := g.limbs[1];
	a0 := lo % big 1000000000;
	a1 := (lo / big 1000000000) % big 1000000000;
	a2 := hi;
	return (a2, a1, a0);
}

wbbuild(neg: int, p: array of big): ref JsRead->Big
{
	lo := big 0;
	hi := big 0;
	for(i := 0; i < len p; i++){
		v1 := lo / big 1000000000;
		v0 := lo % big 1000000000;
		lo = v0 * big 1000000000;
		hi = hi * big 1000000000 + v1;
		lo += p[i];
		if(lo >= big 1000000000000000000){
			lo -= big 1000000000000000000;
			hi++;
		}
	}
	return wbmk(neg, lo, hi);
}

wbmulbig(g: ref JsRead->Big, m: big): ref JsRead->Big
{
	(a2, a1, a0) := wblimbs9(g);
	m1 := m / big 1000000000;
	m0 := m % big 1000000000;
	aa := array[3] of big;
	aa[0] = a0; aa[1] = a1; aa[2] = a2;
	bb := array[2] of big;
	bb[0] = m0; bb[1] = m1;
	prod := array[6] of big;
	for(i := 0; i < 6; i++)
		prod[i] = big 0;
	for(i = 0; i < 3; i++)
		for(j := 0; j < 2; j++)
			prod[i+j] += aa[i] * bb[j];
	carry := big 0;
	for(i = 0; i < 6; i++){
		t := prod[i] + carry;
		prod[i] = t % big 1000000000;
		carry = t / big 1000000000;
	}
	lo := prod[0] + prod[1] * big 1000000000;
	hi := prod[2] + prod[3] * big 1000000000;
	if(prod[4] != big 0)
		hi += prod[4] * big 1000000000000000000;
	return wbmk(g.neg, lo, hi);
}

wbfromrealint(v: real): ref JsRead->Big
{
	x := v;
	if(x < 0.0)
		x = -x;
	# %.0f prints the exact decimal value of the integer double
	s := sys->sprint("%.0f", x);
	if(s == "" || s == "0")
		return wbmk(0, big 0, big 0);
	c0 := big 0;
	c1 := big 0;
	nd := 0;
	for(i := len s - 1; i >= 0; i--){
		c := s[i];
		if(c < '0' || c > '9')
			continue;
		d := big int (c - '0');
		if(nd < 18){
			c0 += d * tdpow10(nd);
		}else if(nd < 36){
			c1 += d * tdpow10(nd - 18);
		}else
			errthrow(E_RANGE, "duration field out of range");
		nd++;
	}
	g := wbmk(0, c0, c1);
	if(v < 0.0)
		g.neg = 1;
	return g;
}

tdpow10(n: int): big
{
	v := big 1;
	for(i := 0; i < n; i++)
		v = v * big 10;
	return v;
}

# divide by 1e9: returns (quotient wide, remainder big)
wbdiv9(g: ref JsRead->Big): (ref JsRead->Big, big)
{
	lo := g.limbs[0];
	hi := g.limbs[1];
	qhi := hi / big 1000000000;
	rhi := hi % big 1000000000;
	qlo := rhi * big 1000000000 + lo / big 1000000000;
	rem := lo % big 1000000000;
	if(g.neg != 0 && rem != big 0){
		# quotient is negative; adjust to keep a positive remainder
		qlo = qlo + big 1;
		if(qlo >= big 1000000000000000000){
			qlo -= big 1000000000000000000;
			qhi++;
		}
		rem = big 1000000000 - rem;
	}
	q := wbmk(g.neg, qlo, qhi);
	return (q, rem);
}


# divide by a scalar that divides 1e18 (1e3/1e6/1e9): quotient + remainder
wbdivd(g: ref JsRead->Big, d: big): (ref JsRead->Big, big)
{
	B := big 1000000000000000000;
	lo := g.limbs[0];
	hi := g.limbs[1];
	qhi := hi / d;
	rhi := hi % d;
	qlo := rhi * (B / d) + lo / d;
	rem := lo % d;
	return (wbmk(g.neg, qlo, qhi), rem);
}

wb2real(g: ref JsRead->Big): real
{
	# exact decimal string round-trips through the JS number parser
	return strnum(wbstr(g));
}

wbtrunc(g: ref JsRead->Big): big
{
	lo := g.limbs[0];
	if(g.neg == 0)
		return lo;
	return -lo;
}

tdmkep(days: int, h: int, mi: int, se: int, ms: int, us: int,
       ns: int, off: int): (big, int)
{
	return (big days * big 86400 + big (h * 3600 + mi * 60 + se) -
		big off, ms * 1000000 + us * 1000 + ns);
}

tddiffdt(a0: ref JsRead->Obj, b0: ref JsRead->Obj, largest: string,
         smallest: string, inc: int, mode: string): JsRead->V
{
	if(tdcalv(a0) != tdcalv(b0))
		errthrow(E_RANGE, "calendars must match");
	lr := tdunitrank(largest);
	sr := tdunitrank(smallest);
	if(lr == 0 || sr == 0 || sr > lr || lr > 10)
		errthrow(E_RANGE, "invalid unit");
	daylen := big 86400000000000;
	ta := big (a0.th * 3600 + a0.tmi * 60 + a0.ts) * big 1000000000 +
		big (a0.tms * 1000000 + a0.tus * 1000 + a0.tns);
	tb := big (b0.th * 3600 + b0.tmi * 60 + b0.ts) * big 1000000000 +
		big (b0.tms * 1000000 + b0.tus * 1000 + b0.tns);
	d := big (daysfrom(b0.ty, b0.tm, b0.td) - daysfrom(a0.ty, a0.tm, a0.td));
	tot := d * daylen + (tb - ta);
	tot0 := tot;
	neg := 0;
	a := a0;
	b := b0;
	if(tot < big 0){
		neg = 1;
		a = b0;
		b = a0;
		tot = -tot;
		ta = big (a.th * 3600 + a.tmi * 60 + a.ts) * big 1000000000 +
			big (a.tms * 1000000 + a.tus * 1000 + a.tns);
		tb = big (b.th * 3600 + b.tmi * 60 + b.ts) * big 1000000000 +
			big (b.tms * 1000000 + b.tus * 1000 + b.tns);
		d = big (daysfrom(b.ty, b.tm, b.td) - daysfrom(a.ty, a.tm, a.td));
	}
	r := ref Dur;
	if(lr == 8){
		tot = tdroundto(tot0, tdunitns(smallest) * big inc, mode);
		sg8 := 1;
		if(tot < big 0){
			sg8 = -1;
			tot = -tot;
		}
		days := tot / daylen;
		trem2 := tot - days * daylen;
		r.w = big (int (days / big 7));
		days = days - big 7 * big (days / big 7);
		r.d = big (int days);
		r.h = big (int (trem2 / big 3600000000000));
		trem2 = trem2 - big r.h * big 3600000000000;
		r.mi = big (int (trem2 / big 60000000000));
		trem2 = trem2 - big r.mi * big 60000000000;
		r.s = big (int (trem2 / big 1000000000));
		trem2 = trem2 - big r.s * big 1000000000;
		r.ms = big (int (trem2 / big 1000000));
		trem2 = trem2 - big r.ms * big 1000000;
		r.us = big (int (trem2 / big 1000));
		r.ns = trem2 % big 1000;
		if(sg8 < 0){
			r.w = -r.w; r.d = -r.d;
			r.h = -r.h; r.mi = -r.mi; r.s = -r.s;
			r.ms = -r.ms; r.us = -r.us; r.ns = -r.ns;
		}
		neg = 0;
	}else if(lr <= 7){
		tot = tdroundto(tot0, tdunitns(smallest) * big inc, mode);
		r = tdmkdurns(tot, lr, sr);
		neg = 0;
	}else{
	    # date part from the (possibly adjusted) local dates, time remainder
	    # handled separately so that a 2.5h end-of-day does not flip a day.
	    # For a negative span the date difference is computed in the
	    # original order, so the calendar anchor is the start date.
	    sdir := 1;
	    if(neg != 0){
		a = a0;
		b = b0;
		ta = big (a.th * 3600 + a.tmi * 60 + a.ts) *
			big 1000000000 +
			big (a.tms * 1000000 + a.tus * 1000 + a.tns);
		tb = big (b.th * 3600 + b.tmi * 60 + b.ts) *
			big 1000000000 +
			big (b.tms * 1000000 + b.tus * 1000 + b.tns);
		sdir = -1;
		neg = 0;
	    }
	    trem8 := tb - ta;
	    bday8 := daysfrom(b.ty, b.tm, b.td);
	    if(sdir > 0){
		if(trem8 < big 0){
			bday8--;
			trem8 = trem8 + daylen;
		}
	    }else if(trem8 > big 0){
		bday8++;
		trem8 = trem8 - daylen;
	    }
	    (by8, bm8, bd8) := civilfrom(bday8);
	    cal2 := tdcalv(a);
	    pa := tdnew(TD_PDATE);
	    pa.ty = a.ty; pa.tm = a.tm; pa.td = a.td;
	    pa.boxed = cal2;
	    pb := tdnew(TD_PDATE);
	    pb.ty = by8; pb.tm = bm8; pb.td = bd8;
	    pb.boxed = cal2;
	    dv2 := tddate_until(pa, pb, largest);
	    dd2 := tdreaddur(dv2);
	    ly8 := int dd2.y;
	    lmo8 := int dd2.mo;
	    lw8 := int dd2.w;
	    ld8 := int dd2.d;
	    totm8 := ly8 * 12 + lmo8;
	    mlen := 30;
	    if(tdcalreal(cal2) == 1){
		(cy8, cm8, cd8) := tdi2c(cal2, a.ty, a.tm, a.td);
		(ncy8, ncm8, ncd8) := tdcaladdup(cal2, cy8, cm8,
			cd8, ly8, lmo8);
		(ecy8, ecm8, ecd8) := tdcaladdup(cal2, cy8, cm8,
			cd8, ly8, lmo8 + sdir);
		mlen = daysfrom(ecy8, ecm8, ecd8) -
			daysfrom(ncy8, ncm8, ncd8);
		if(mlen < 0)
			mlen = -mlen;
		if(mlen == 0)
			mlen = tdcaldim(cal2, ncy8, ncm8);
	    }else{
		(my8, mm8, md8) := tdaddmonths(a.ty, a.tm, a.td,
			totm8);
		(ey8, em8, ed8) := tdaddmonths(a.ty, a.tm, a.td,
			totm8 + sdir);
		mlen = daysfrom(ey8, em8, ed8) -
			daysfrom(my8, mm8, md8);
		if(mlen < 0)
			mlen = -mlen;
		if(mlen == 0)
			mlen = tddim(my8, mm8);
	    }
	    sr8 := tdunitrank(smallest);
	    mode8 := mode;
	    if(neg != 0){
		if(mode == "ceil")
			mode8 = "floor";
		else if(mode == "floor")
			mode8 = "ceil";
		else if(mode == "halfCeil")
			mode8 = "halfFloor";
		else if(mode == "halfFloor")
			mode8 = "halfCeil";
	    }
	    dayfrac := real trem8 / real daylen;
	    if(sr8 == 10 || sr8 == 9){
		ay8 := a.ty; am8 := a.tm; ad8 := a.td;
		if(tdcalreal(cal2) == 1)
			(ay8, am8, ad8) = tdi2c(cal2, ay8, am8, ad8);
		endns := big daysfrom(b.ty, b.tm, b.td) * daylen + tb;
		r1: int;
		e1: big;
		e2: big;
		if(sr8 == 10){
			r1 = (ly8 / inc) * inc;
			(b1y, b1m, b1d) := tdcaladdiso0(cal2,
				ay8, am8, ad8, r1, 0);
			(b2y, b2m, b2d) := tdcaladdiso0(cal2,
				ay8, am8, ad8, r1 + sdir * inc, 0);
			e1 = big daysfrom(b1y, b1m, b1d) * daylen + ta;
			e2 = big daysfrom(b2y, b2m, b2d) * daylen + ta;
		}else{
			(miy, mim, mid) := tdcaladdiso0(cal2,
				ay8, am8, ad8, ly8, lmo8);
			cyb := miy; cmb := mim; cdb := mid;
			if(tdcalreal(cal2) == 1)
				(cyb, cmb, cdb) = tdi2c(cal2,
					miy, mim, mid);
			r1 = tdmindex(cal2, cyb, cmb) -
				tdmindex(cal2, ay8, am8);
			r1 = (r1 / inc) * inc;
			(b1y, b1m, b1d) := tdcaladdiso0(cal2,
				ay8, am8, ad8, 0, r1);
			(b2y, b2m, b2d) := tdcaladdiso0(cal2,
				ay8, am8, ad8, 0, r1 + sdir * inc);
			e1 = big daysfrom(b1y, b1m, b1d) * daylen + ta;
			e2 = big daysfrom(b2y, b2m, b2d) * daylen + ta;
		}
		prog := 0.0;
		if(e2 != e1)
			prog = real (endns - e1) / real (e2 - e1);
		val := real r1 + real sdir * prog * real inc;
		rv := tdroundrealf(val, real inc, mode8);
		if(sr8 == 10){
			r.y = big trealint(rv);
			r.mo = big 0;
		}else{
			nm8 := trealint(rv);
			if(lr == 9){
				r.y = big 0;
				r.mo = big nm8;
			}else{
				mpy8 := 12;
				if(tdcalreal(cal2) == 1)
					mpy8 = tdcalmonthsy(cal2, ay8);
				r.y = big (nm8 / mpy8);
				r.mo = big (nm8 % mpy8);
			}
		}
		r.w = big 0; r.d = big 0;
		r.h = big 0; r.mi = big 0; r.s = big 0;
		r.ms = big 0; r.us = big 0; r.ns = big 0;
	    }else if(sr8 == 8){
		val := (real (lw8 * 7 + ld8) + dayfrac) / 7.0;
		rv := tdroundrealf(val, real inc, mode8);
		r.w = big (int rv);
		r.d = big 0;
		if(lr == 9)
			r.mo = big totm8;
		else{
			r.y = big (totm8 / 12);
			r.mo = big (totm8 % 12);
		}
		r.h = big 0; r.mi = big 0; r.s = big 0;
		r.ms = big 0; r.us = big 0; r.ns = big 0;
	    }else if(sr8 == 7){
		val := real (lw8 * 7 + ld8) + dayfrac;
		rv := tdroundrealf(val, real inc, mode8);
		nd8 := int rv;
		if(largest == "week"){
			r.w = big (nd8 / 7);
			r.d = big (nd8 % 7);
		}else{
			r.w = big 0;
			r.d = big nd8;
		}
		if(lr == 9)
			r.mo = big totm8;
		else{
			r.y = big (totm8 / 12);
			r.mo = big (totm8 % 12);
		}
		r.h = big 0; r.mi = big 0; r.s = big 0;
		r.ms = big 0; r.us = big 0; r.ns = big 0;
	    }else{
		trem8 = tdroundto(trem8,
			tdunitns(smallest) * big inc, mode8);
		if(trem8 >= daylen){
			trem8 = trem8 - daylen;
			ld8++;
		}else if(trem8 <= -daylen){
			trem8 = trem8 + daylen;
			ld8--;
		}
		r.y = big ly8;
		r.mo = big lmo8;
		r.w = big lw8;
		r.d = big ld8;
		r.h = big (int (trem8 / big 3600000000000));
		trem8 = trem8 - r.h * big 3600000000000;
		r.mi = big (int (trem8 / big 60000000000));
		trem8 = trem8 - r.mi * big 60000000000;
		r.s = big (int (trem8 / big 1000000000));
		trem8 = trem8 - r.s * big 1000000000;
		r.ms = big (int (trem8 / big 1000000));
		trem8 = trem8 - r.ms * big 1000000;
		r.us = big (int (trem8 / big 1000));
		r.ns = trem8 % big 1000;
	    }
	}
	if(neg){
		r.y = -r.y; r.mo = -r.mo; r.w = -r.w; r.d = -r.d;
		r.h = -r.h; r.mi = -r.mi; r.s = -r.s;
		r.ms = -r.ms; r.us = -r.us; r.ns = -r.ns;
	}
	return tdmkdur(r);
}

# RangeError when the calendar part cannot be normalized to < 2^32 days or
# the time part would move the date outside the representable range.
tdreldurcheck(r: ref Dur)
{
	dpart := r.d + big 7 * r.w;
	if(dpart >= big 4294967296 || dpart <= -big 4294967296)
		errthrow(E_RANGE, "date duration is out of range");
	tsec := r.h * big 3600 + r.mi * big 60 + r.s;
	if(tsec >= big 100000000000000 || tsec <= -big 100000000000000)
		errthrow(E_RANGE, "time duration is out of range");
}

tdaddpdt(o: ref JsRead->Obj, r: ref Dur, sg: int): ref JsRead->Obj
{
	months := sg * int (r.y * big 12 + r.mo);
	(ny, nm, nd) := tdaddmonths(o.ty, o.tm, o.td, months);
	day0 := daysfrom(ny, nm, nd) + sg * int (r.w * big 7 + r.d);
	daylen := big 86400000000000;
	base := big day0 * daylen +
		big ((o.th * 3600 + o.tmi * 60 + o.ts)) * big 1000000000 +
		big (o.tms * 1000000 + o.tus * 1000 + o.tns);
	delta := ((r.h * big 3600 + r.mi * big 60 + r.s) * big 1000000000 +
		(r.ms * big 1000000 + r.us * big 1000 + r.ns)) * big sg;
	tot := base + delta;
	fd := tot / daylen;
	rem := tot - fd * daylen;
	if(rem < big 0){
		fd--;
		rem += daylen;
	}
	(fy, fm, fdd) := civilfrom(int fd);
	h := int (rem / big 3600000000000);
	rem = rem - big h * big 3600000000000;
	mi := int (rem / big 60000000000);
	rem = rem - big mi * big 60000000000;
	se := int (rem / big 1000000000);
	frac := int (rem - big se * big 1000000000);
	o2 := tdnew(TD_DATETIME);
	o2.ty = fy; o2.tm = fm; o2.td = fdd;
	o2.th = h; o2.tmi = mi; o2.ts = se;
	o2.tms = frac / 1000000; o2.tus = frac / 1000 % 1000;
	o2.tns = frac % 1000;
	return o2;
}

# does an ISO date-time string carry an explicit UTC offset?
tdhasoff(s: string): int
{
	for(i := 10; i < len s; i++){
		c := s[i];
		if(c == 'Z' || c == 'z' || c == '+' || c == '-')
			return 1;
	}
	return 0;
}

tdparse_instant(s0: string, reqoff: int): (big, int, int)
{
	i: int;
	tdcheckannots(s0);
	s := tdstripannot(s0);
	sep := -1;
	for(i = 0; i < len s; i++)
		if(s[i] == 'T' || s[i] == 't' || s[i] == ' '){
			sep = i;
			break;
		}
	if(sep < 0)
		return (big 0, 0, 0);
	(y, mo, d, ok) := tdparse_date(s[0:sep]);
	if(!ok)
		return (big 0, 0, 0);
	rest := s[sep+1:];
	hadzone := 0;
	if(len rest > 0 && (rest[len rest-1] == 'Z' || rest[len rest-1] == 'z')){
		rest = rest[0:len rest-1];
		hadzone = 1;
	}
	off := 0;
	cut := -1;
	for(i = 1; i < len rest; i++)
		if(rest[i] == '+' || rest[i] == '-'){
			cut = i;
			break;
		}
	if(cut >= 0){
		(ov, ook) := tdparse_offset(rest[cut:]);
		if(ook == 0)
			return (big 0, 0, 0);
		off = ov;
		hadzone = 1;
		rest = rest[0:cut];
	}
	if(reqoff != 0 && hadzone == 0)
		return (big 0, 0, 0);
	(h, mi, se, ms, us, ns, ok2) := tdparse_time(rest);
	if(!ok2)
		return (big 0, 0, 0);
	days := daysfrom(y, mo, d);
	if(!tdvalid(y, mo, d) || h > 23 || mi > 59 || se > 60)
		return (big 0, 0, 0);
	if(se == 60)
		se = 59;
	(sec, nsec) := tdmkep(days, h, mi, se, ms, us, ns, off);
	tdvalidsec(sec);
	return (sec, nsec, 1);
}

tdinstant(v: JsRead->V): big
{
	if(v.tag == JsRead->VBIG)
		return v.bigv;
	return big 0;
}

# ToTemporalInstant-like conversion for any argument value
tdasinstantv(v: JsRead->V): (big, int)
{
	if(tdis(v, TD_INSTANT))
		return (v.o.tsec, v.o.tnsec);
	if(tdis(v, TD_ZDT))
		return (v.o.tsec, v.o.tnsec);
	s := "";
	if(v.tag == JsRead->VSTR)
		s = v.s;
	else if(v.tag == JsRead->VOBJ || v.tag == JsRead->VFUNC ||
		v.tag == VNATIVE){
		if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
			typethrow("cannot convert a Symbol to an instant");
		s = strval(toprim(curg, currr, v, "string"));
	}else
		typethrow("cannot convert to Instant");
	(esec, ensec, eok) := tdparse_instant(s, 1);
	if(!eok)
		errthrow(E_RANGE, "invalid instant string");
	return (esec, ensec);
}

# a zone that is not a table lookup: (1, offset) for UTC, GMT, Z and
# numeric offsets (including a date-time string used as a time zone)
tzfixed(z: string): (int, int)
{
	if(z == "" || z == "UTC" || z == "utc" || z == "Z" || z == "z")
		return (1, 0);
	lz := tdlower(z);
	if(lz == "gmt" || lz == "utc")
		return (1, 0);
	if(tzisname(z) != 0)
		return (0, 0);
	# a date-time string used as a time zone: take its offset
	for(i := 10; i < len z; i++)
		if(z[i] == '+' || z[i] == '-'){
			sg := 1;
			if(z[i] == '-')
				sg = -1;
			(hh, k1) := tdnum(z, i + 1, 2);
			mm := 0;
			if(k1 == 2 && i + 3 < len z && z[i+3] == ':')
				(mm, k1) = tdnum(z, i + 4, 2);
			return (1, sg * (hh * 3600 + mm * 60));
		}
	if(z[0] == '+' || z[0] == '-'){
		sign := 1;
		if(z[0] == '-')
			sign = -1;
		(h, k1) := tdnum(z, 1, 2);
		mi := 0;
		if(len z >= 5 && z[3] == ':')
			(mi, k1) = tdnum(z, 4, 2);
		else if(len z >= 5)
			(mi, k1) = tdnum(z, 3, 2);
		return (1, sign * (h * 3600 + mi * 60));
	}
	return (0, 0);
}

# offset of a zone with no instant available: fixed zones keep their
# offset, named zones report the offset in force before any transition
tzoffset(z: string): int
{
	(fx, off) := tzfixed(z);
	if(fx)
		return off;
	i := tzfind(z);
	if(i < 0)
		return 0;
	buf := array[8] of byte;
	if(tzfdb == nil || sys->pread(tzfdb, buf, 8, big tzfrecs[i]) != 8)
		return 0;
	return tzbe32i(buf, 0);
}

# Park-Miller generator behind Math.random
mrandnext()
{
	mseed = (mseed * big 16807) % big 2147483647;
	if(mseed <= big 0)
		mseed = big 1;
}

mrandval(): real
{
	return real mseed / 2147483647.0;
}

tzbe32u(b: array of byte, p: int): big
{
	v := big 0;
	for(i := 0; i < 4; i++)
		v = v * big 256 + big int b[p+i];
	return v;
}

tzbe32i(b: array of byte, p: int): int
{
	v := tzbe32u(b, p);
	if(v >= big 2147483648)
		return int (v - big 4294967296);
	return int v;
}

tzbe64(b: array of byte, p: int): big
{
	v := tzbe32u(b, p) * big 4294967296 + tzbe32u(b, p + 4);
	if(v >= big 9223372036854775808)
		return v - big 18446744073709551616;
	return v;
}

tzfload(): int
{
	if(tzfstate != 0)
		return tzfstate == 1;
	tzfstate = -1;
	fd := sys->open("/lib/tzdata", Sys->OREAD);
	if(fd == nil)
		return 0;
	buf := array[2097152] of byte;
	got := sys->pread(fd, buf, len buf, big 0);
	if(got < 8)
		return 0;
	if(buf[0] != byte 'T' || buf[1] != byte 'Z' ||
	   buf[2] != byte 'D' || buf[3] != byte '1')
		return 0;
	n := int tzbe32u(buf, 4);
	if(n <= 0 || n > 100000)
		return 0;
	names := array[n] of string;
	lnames := array[n] of string;
	recs := array[n] of int;
	p := 8;
	for(i := 0; i < n; i++){
		if(p + 2 > got)
			return 0;
		nl := (int buf[p] << 8) | int buf[p+1];
		p += 2;
		if(nl <= 0 || p + nl + 4 > got)
			return 0;
		names[i] = string buf[p:p+nl];
		lnames[i] = tdlower(names[i]);
		p += nl;
		recs[i] = int tzbe32u(buf, p);
		p += 4;
	}
	tzfdb = fd;
	tzfbuf = buf;
	tzflen = got;
	tzfnames = names;
	tzflnames = lnames;
	tzfrecs = recs;
	tzfn = n;
	tzlidx = -1;
	tzfstate = 1;
	return 1;
}

tzcmp(a: string, b: string): int
{
	for(i := 0; i < len a && i < len b; i++){
		if(int a[i] < int b[i])
			return -1;
		if(int a[i] > int b[i])
			return 1;
	}
	if(len a < len b)
		return -1;
	if(len a > len b)
		return 1;
	return 0;
}

tzfind(z: string): int
{
	if(!tzfload())
		return -1;
	if(tzlidx >= 0 && tzlname == z)
		return tzlidx;
	lo := 0;
	hi := tzfn - 1;
	while(lo <= hi){
		mid := (lo + hi) / 2;
		c := tzcmp(tzfnames[mid], z);
		if(c == 0){
			tzlname = z;
			tzlidx = mid;
			return mid;
		}
		if(c < 0)
			lo = mid + 1;
		else
			hi = mid - 1;
	}
	l := tdlower(z);
	for(li := 0; li < tzfn; li++)
		if(tzflnames[li] == l){
			tzlname = z;
			tzlidx = li;
			return li;
		}
	return -1;
}

# offset in force at UTC instant t for zone record i
tzoffat(i: int, t: big): int
{
	off := tzfrecs[i];
	if(tzfbuf == nil || off < 0 || off + 8 > tzflen)
		return 0;
	buf := tzfbuf;
	init := tzbe32i(buf, off);
	cnt := int tzbe32u(buf, off + 4);
	if(cnt <= 0 || cnt > 1000000)
		return init;
	if(off + 8 + cnt * 13 > tzflen)
		return init;
	lo := 0;
	hi := cnt - 1;
	best := -1;
	while(lo <= hi){
		mid := (lo + hi) / 2;
		if(tzbe64(buf, off + 8 + mid * 13) <= t){
			best = mid;
			lo = mid + 1;
		}else
			hi = mid - 1;
	}
	if(best < 0)
		return init;
	return tzbe32i(buf, off + 8 + best * 13 + 8);
}

# UTC offset of zone z at instant t
tzoffsetat(z: string, t: big): int
{
	(fx, off) := tzfixed(z);
	if(fx)
		return off;
	i := tzfind(z);
	if(i < 0)
		return 0;
	return tzoffat(i, t);
}

# UTC instant for local second l in zone z, and the offset used.
# Disambiguation is "compatible": overlaps take the earlier instant,
# gaps use the offset in force before the transition.
tzutc(z: string, l: big): (big, int)
{
	(fx, foff) := tzfixed(z);
	if(fx)
		return (l - big foff, foff);
	i := tzfind(z);
	if(i < 0)
		return (l, 0);
	o1 := tzoffat(i, l);
	c1 := l - big o1;
	o2 := tzoffat(i, c1);
	if(o2 == o1)
		return (c1, o1);
	c2 := l - big o2;
	ok1 := tzoffat(i, c1) == o1;
	ok2 := tzoffat(i, c2) == o2;
	if(ok1 && ok2){
		if(c1 <= c2)
			return (c1, o1);
		return (c2, o2);
	}
	if(ok1)
		return (c1, o1);
	if(ok2)
		return (c2, o2);
	# gap: the offset before the transition is the smaller one
	if(o1 <= o2)
		return (c1, o1);
	return (c2, o2);
}

tzoffstr(off: int): string
{
	sign := "+";
	if(off < 0){
		sign = "-";
		off = -off;
	}
	h := off / 3600;
	mi := off / 60 % 60;
	return sign + tdpad(h, 2) + ":" + tdpad(mi, 2);
}

tdzdt_fill(o: ref JsRead->Obj)
{
	o.tstr = tzcanon(o.tstr);
	off := tzoffsetat(o.tstr, o.tsec);
	loc := o.tsec + big off;
	days := tfloorb(loc, big 86400);
	sod := loc - days * big 86400;
	(y, mo, d) := civilfrom(int days);
	o.ty = y; o.tm = mo; o.td = d;
	o.th = int (sod / big 3600);
	rem := sod - big o.th * big 3600;
	o.tmi = int (rem / big 60);
	o.ts = int (rem - big o.tmi * big 60);
	frac := o.tnsec;
	o.tms = frac / 1000000;
	o.tus = frac / 1000 % 1000;
	o.tns = frac % 1000;
}

tdclone(o: ref JsRead->Obj): ref JsRead->Obj
{
	c := tdnew(o.cls);
	c.ty = o.ty; c.tm = o.tm; c.td = o.td;
	c.th = o.th; c.tmi = o.tmi; c.ts = o.ts;
	c.tms = o.tms; c.tus = o.tus; c.tns = o.tns;
	c.tbig = o.tbig;
	c.tsec = o.tsec;
	c.tnsec = o.tnsec;
	c.tstr = o.tstr;
	c.boxed = o.boxed;
	return c;
}

tdzdt_new(sec: big, nsec: int, zone: string): JsRead->V
{
	o := tdnew(TD_ZDT);
	o.tsec = sec;
	o.tnsec = nsec;
	o.tstr = zone;
	tdzdt_fill(o);
	return mkobj(o);
}

# PrepareTemporalFields for a ZonedDateTime property bag, in spec order.
# Returns the local datetime, the time zone string, the offset string and
# whether an offset field was present.
tdbagofs: string;

# ISO property bag readers for PlainDate / PlainDateTime, in spec order.
tdbagpi(x: JsRead->V, name: string): (int, int)
{
	v := getprop(x, name);
	if(v.tag == JsRead->VUNDEF)
		return (0, 0);
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow(name + " cannot convert to a number");
	if(v.tag == JsRead->VBIG)
		typethrow(name + " cannot convert to a number");
	z := numval(toprim(curg, currr, v, "number"));
	if(isnanx(z))
		return (0, 1);
	if(isinfx(z) || z >= 2147483647.0 || z <= -2147483648.0)
		errthrow(E_RANGE, name + " is out of range");
	return (tdtrunc(z), 1);
}

tdbagmc(x: JsRead->V): (int, int, int)
{
	v := getprop(x, "monthCode");
	if(v.tag == JsRead->VUNDEF)
		return (-1, 0, 0);
	s := tdstrv(v, "monthCode");
	mo := -1;
	leap := 0;
	ok := 0;
	if(len s == 3 || (len s == 4 && s[3] == 'L')){
		if(s[0] == 'M' && s[1] >= '0' && s[1] <= '9' &&
		   s[2] >= '0' && s[2] <= '9'){
			mo = (int s[1] - '0') * 10 + int s[2] - '0';
			ok = 1;
			if(len s == 4)
				leap = 1;
		}
	}
	if(ok == 0)
		errthrow(E_RANGE, "invalid monthCode");
	return (mo, 1, leap);
}

tdpdbag(x: JsRead->V, opts: JsRead->V): ref JsRead->Obj
{
	cal := tdcalinput(x);
	if(cal != "" && cal != "iso8601"){
		tdsetoverflow(opts);
		return tdasdate(x);
	}
	(day, bday) := tdbagpi(x, "day");
	(month, bmon) := tdbagpi(x, "month");
	(mcode, bmc, mleap) := tdbagmc(x);
	(year, byr) := tdbagpi(x, "year");
	tdobjopts(opts);
	ovf := tdoptstr(opts, "overflow", "constrain");
	tdreject = 0;
	if(ovf == "reject")
		tdreject = 1;
	if(bday == 0 || byr == 0 || (bmon == 0 && bmc == 0))
		typethrow("required field is missing");
	if(bmon != 0 && month < 1)
		errthrow(E_RANGE, "invalid month");
	if(day < 1)
		errthrow(E_RANGE, "invalid day");
	if(bmc != 0 && bmon != 0 && mcode != month)
		errthrow(E_RANGE, "month and monthCode conflict");
	if(bmc != 0){
		if(mcode < 1 || mcode > 12 ||
		   (mleap != 0 && mcode != 2))
			errthrow(E_RANGE, "invalid monthCode for calendar");
		if(bmon == 0)
			month = mcode;
	}
	if(tdreject != 0){
		if(month > 12 || !tdvalid(year, month, day))
			errthrow(E_RANGE, "invalid date");
	}
	(y3, m3, d3) := tdclampdate(year, month, day);
	if(!tdvalidpdt(y3, m3, d3, 1, 0, 0, 0, 0, 0))
		errthrow(E_RANGE, "date is outside the representable range");
	o := tdnew(TD_PDATE);
	o.ty = y3; o.tm = m3; o.td = d3;
	return o;
}

tdpdtbag(x: JsRead->V, opts: JsRead->V): ref JsRead->Obj
{
	cal := tdcalinput(x);
	if(cal != "" && cal != "iso8601"){
		tdsetoverflow(opts);
		return tdaspdt(x);
	}
	(day, bday) := tdbagpi(x, "day");
	(hour, bhr) := tdbagpi(x, "hour");
	(us, bus) := tdbagpi(x, "microsecond");
	(ms, bms) := tdbagpi(x, "millisecond");
	(mi, bmi) := tdbagpi(x, "minute");
	(month, bmon) := tdbagpi(x, "month");
	(mcode, bmc, mleap) := tdbagmc(x);
	(ns, bns) := tdbagpi(x, "nanosecond");
	(sec, bsec) := tdbagpi(x, "second");
	(year, byr) := tdbagpi(x, "year");
	tdobjopts(opts);
	ovf := tdoptstr(opts, "overflow", "constrain");
	tdreject = 0;
	if(ovf == "reject")
		tdreject = 1;
	if(bday == 0 || byr == 0 || (bmon == 0 && bmc == 0))
		typethrow("required field is missing");
	if(bmon != 0 && month < 1)
		errthrow(E_RANGE, "invalid month");
	if(day < 1)
		errthrow(E_RANGE, "invalid day");
	if(bmc != 0 && bmon != 0 && mcode != month)
		errthrow(E_RANGE, "month and monthCode conflict");
	if(bmc != 0){
		if(mcode < 1 || mcode > 12 ||
		   (mleap != 0 && mcode != 2))
			errthrow(E_RANGE, "invalid monthCode for calendar");
		if(bmon == 0)
			month = mcode;
	}
	if(sec == 60){
		if(tdreject != 0)
			errthrow(E_RANGE, "invalid second");
		sec = 59;
	}
	if(tdreject != 0){
		if(month > 12 || hour > 23 || hour < 0 ||
		   mi > 59 || mi < 0 || sec > 59 || sec < 0 ||
		   ms > 999 || ms < 0 || us > 999 || us < 0 ||
		   ns > 999 || ns < 0 ||
		   !tdvalid(year, month, day))
			errthrow(E_RANGE, "invalid datetime");
	}
	(y3, m3, d3) := tdclampdate(year, month, day);
	if(hour < 0) hour = 0;
	if(hour > 24) hour = 24;
	if(mi < 0) mi = 0;
	if(mi > 59) mi = 59;
	if(sec < 0) sec = 0;
	if(sec > 59) sec = 59;
	if(ms < 0) ms = 0;
	if(ms > 999) ms = 999;
	if(us < 0) us = 0;
	if(us > 999) us = 999;
	if(ns < 0) ns = 0;
	if(ns > 999) ns = 999;
	dayinc := 0;
	if(hour == 24){
		if(mi != 0 || sec != 0 || ms != 0 || us != 0 || ns != 0)
			errthrow(E_RANGE, "invalid time");
		hour = 0;
		dayinc = 1;
	}
	o := tdnew(TD_DATETIME);
	o.ty = y3; o.tm = m3; o.td = d3;
	o.th = hour; o.tmi = mi; o.ts = sec;
	o.tms = ms; o.tus = us; o.tns = ns;
	if(dayinc != 0){
		z9 := daysfrom(o.ty, o.tm, o.td) + 1;
		(zy9, zm9, zd9) := civilfrom(z9);
		o.ty = zy9; o.tm = zm9; o.td = zd9;
	}
	if(!tdvalidpdt(o.ty, o.tm, o.td, o.th, o.tmi, o.ts,
	   o.tms, o.tus, o.tns))
		errthrow(E_RANGE, "datetime is outside the representable range");
	return o;
}

tdzdtbag(x: JsRead->V, opts: JsRead->V):
	(ref JsRead->Obj, string, string, int)
{
	cal := tdcalinput(x);
	if(cal != "" && cal != "iso8601"){
		# non-ISO calendars keep the calendar-aware field reader; the
		# overflow option has to be in effect while fields are clamped
		tdobjopts(opts);
		tdoptstr(opts, "disambiguation", "compatible");
		tdbagofs = tdoptstr(opts, "offset", "reject");
		ovf0x := tdoptstr(opts, "overflow", "constrain");
		tdreject = 0;
		if(ovf0x == "reject")
			tdreject = 1;
		o := tdaspdt(x);
		tzv0 := getprop(x, "timeZone");
		if(tzv0.tag == JsRead->VUNDEF)
			typethrow("timeZone is required");
		zone0 := tdtzid(tzv0);
		offstr0 := "";
		hasoff0 := 0;
		ov0 := getprop(x, "offset");
		if(ov0.tag != JsRead->VUNDEF){
			offstr0 = tdstrv(ov0, "offset");
			hasoff0 = 1;
			(o0, ok0) := tdparse_offset(offstr0);
			if(ok0 == 0)
				errthrow(E_RANGE, "invalid offset string");
		}
		return (o, zone0, offstr0, hasoff0);
	}
	dv9 := getprop(x, "day");
	day := 1;
	hasday := dv9.tag != JsRead->VUNDEF;
	if(hasday != 0)
		day = tdintv(dv9);
	hour := tdobjint(x, "hour", 0);
	us := tdobjint(x, "microsecond", 0);
	ms := tdobjint(x, "millisecond", 0);
	mi := tdobjint(x, "minute", 0);
	month := 0;
	hasmonth := 0;
	mv := getprop(x, "month");
	if(mv.tag != JsRead->VUNDEF){
		month = tdintv(mv);
		hasmonth = 1;
	}
	mcode := -1;
	mleap := 0;
	mcv := getprop(x, "monthCode");
	if(mcv.tag != JsRead->VUNDEF){
		mcs := tdstrv(mcv, "monthCode");
		mcode = 0;
		okm := 0;
		if(len mcs == 3 || (len mcs == 4 && mcs[3] == 'L')){
			if(mcs[0] == 'M' && mcs[1] >= '0' && mcs[1] <= '9' &&
			   mcs[2] >= '0' && mcs[2] <= '9'){
				mcode = (int mcs[1] - '0') * 10 +
					int mcs[2] - '0';
				okm = 1;
				if(len mcs == 4)
					mleap = 1;
			}
		}
		if(okm == 0)
			errthrow(E_RANGE, "invalid monthCode");
	}
	ns := tdobjint(x, "nanosecond", 0);
	offstr := "";
	hasoff := 0;
	ov := getprop(x, "offset");
	if(ov.tag != JsRead->VUNDEF){
		offstr = tdstrv(ov, "offset");
		hasoff = 1;
		(o9, ok9) := tdparse_offset(offstr);
		if(ok9 == 0)
			errthrow(E_RANGE, "invalid offset string");
	}
	sec := tdobjint(x, "second", 0);
	tzv := getprop(x, "timeZone");
	if(tzv.tag == JsRead->VUNDEF)
		typethrow("timeZone is required");
	zone := tdtzid(tzv);
	yv := getprop(x, "year");
	if(yv.tag == JsRead->VUNDEF)
		typethrow("year is required");
	year := tdintv(yv);
	# options are read and cast before any algorithmic validation
	tdobjopts(opts);
	tdoptstr(opts, "disambiguation", "compatible");
	tdbagofs = tdoptstr(opts, "offset", "reject");
	ovf99 := tdoptstr(opts, "overflow", "constrain");
	tdreject = 0;
	if(ovf99 == "reject")
		tdreject = 1;
	# required fields are checked before suitability: TypeError for a bag
	# that does not describe a date at all
	if(hasmonth == 0 && mcode < 0)
		typethrow("month is required");
	if(hasday == 0)
		typethrow("day is required");
	# suitability checks (after every field has been read)
	if(hasmonth != 0 && mcode >= 0 && mcode != month)
		errthrow(E_RANGE, "month and monthCode conflict");
	if(mcode >= 0){
		if(mcode < 1 || mcode > 12 ||
		   (mleap != 0 && mcode != 2 &&
		    !(mcode == 5 && tdcalreal(cal) == 1)))
			errthrow(E_RANGE, "invalid monthCode for calendar");
		if(hasmonth == 0)
			month = mcode;
	}
	if(hasmonth != 0 && month < 1)
		errthrow(E_RANGE, "invalid month");
	if(day < 1)
		errthrow(E_RANGE, "invalid day");
	if(tdreject != 0){
		if(month < 1 || month > 12 || day < 1 || day > 31 ||
		   hour < 0 || hour > 23 || mi < 0 || mi > 59 ||
		   sec < 0 || sec > 59 || ms < 0 || ms > 999 ||
		   us < 0 || us > 999 || ns < 0 || ns > 999)
			errthrow(E_RANGE, "invalid datetime field");
	}
	if(hour < 0) hour = 0;
	if(hour > 24) hour = 24;
	if(mi < 0) mi = 0;
	if(mi > 59) mi = 59;
	if(sec < 0) sec = 0;
	if(sec > 59) sec = 59;
	if(ms < 0) ms = 0;
	if(ms > 999) ms = 999;
	if(us < 0) us = 0;
	if(us > 999) us = 999;
	if(ns < 0) ns = 0;
	if(ns > 999) ns = 999;
	(y3, m3, d3) := tdclampdate(year, month, day);
	if(tdreject != 0 && (month != m3 || day != d3 ||
	   !tdvalid(year, month, day)))
		errthrow(E_RANGE, "invalid date");
	o := tdnew(TD_DATETIME);
	o.ty = y3; o.tm = m3; o.td = d3;
	o.th = hour; o.tmi = mi; o.ts = sec;
	o.tms = ms; o.tus = us; o.tns = ns;
	if(cal != "" && cal != "iso8601")
		o.boxed = cal;
	if(hour == 24){
		if(mi != 0 || sec != 0 || ms != 0 || us != 0 || ns != 0)
			errthrow(E_RANGE, "invalid time");
		o.th = 0;
		z9 := daysfrom(o.ty, o.tm, o.td) + 1;
		(zy9, zm9, zd9) := civilfrom(z9);
		o.ty = zy9; o.tm = zm9; o.td = zd9;
	}
	return (o, zone, offstr, hasoff);
}

tdintv(v: JsRead->V): int
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("cannot convert a Symbol to a number");
	if(v.tag == JsRead->VBIG)
		typethrow("cannot convert a BigInt to a number");
	z := numval(toprim(curg, currr, v, "number"));
	if(isnanx(z) || isinfx(z))
		errthrow(E_RANGE, "invalid field");
	if(z >= 2147483647.0 || z <= -2147483648.0)
		errthrow(E_RANGE, "field out of range");
	if(z != real tdtrunc(z))
		errthrow(E_RANGE, "non-integer field");
	return tdtrunc(z);
}

tdstrv(v: JsRead->V, name: string): string
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow(name + " cannot convert to a string");
	p := toprim(curg, currr, v, "string");
	if(p.tag != JsRead->VSTR)
		typethrow(name + " must be a string");
	return p.s;
}

tdaspdt(v: JsRead->V): ref JsRead->Obj
{
	if(tdis(v, TD_DATETIME))
		return v.o;
	if(v.tag == JsRead->VSTR){
		tdcheckannots(v.s);
		tdnouz(v.s);
		tdcheckcalannots(v.s);
		(y, mo, d, h, mi, se, ms, us, ns, ok) := tdparse_dt(tdstripannot(v.s));
		if(!ok)
			errthrow(E_RANGE, "invalid datetime string");
		if(h > 23 || mi > 59 || se > 60)
			errthrow(E_RANGE, "invalid datetime");
		if(se == 60)
			se = 59;
		if(!tdvalidpdt(y, mo, d, h, mi, se, ms, us, ns))
			errthrow(E_RANGE, "invalid datetime");
		o := tdnew(TD_DATETIME);
		o.ty = y; o.tm = mo; o.td = d;
		o.th = h; o.tmi = mi; o.ts = se; o.tms = ms; o.tus = us; o.tns = ns;
		ccs := tdcalinput(v);
		if(ccs != "")
			o.boxed = ccs;
		return o;
	}
	if(v.tag == JsRead->VOBJ){
		dobj := tdasdate(v);
		h := tdobjint(v, "hour", 0);
		mi := tdobjint(v, "minute", 0);
		se := tdobjint(v, "second", 0);
		ms := tdobjint(v, "millisecond", 0);
		us := tdobjint(v, "microsecond", 0);
		ns := tdobjint(v, "nanosecond", 0);
		if(h < 0) h = 0; if(h > 24) h = 24;
		if(mi < 0) mi = 0; if(mi > 59) mi = 59;
		if(se < 0) se = 0; if(se > 59) se = 59;
		if(ms < 0) ms = 0; if(ms > 999) ms = 999;
		if(us < 0) us = 0; if(us > 999) us = 999;
		if(ns < 0) ns = 0; if(ns > 999) ns = 999;
		o := tdnew(TD_DATETIME);
		o.ty = dobj.ty; o.tm = dobj.tm; o.td = dobj.td;
		o.th = h; o.tmi = mi; o.ts = se; o.tms = ms; o.tus = us; o.tns = ns;
		cvp := tdcalinput(v);
		if(cvp != "")
			o.boxed = cvp;
		if(h == 24){
			if(mi != 0 || se != 0 || ms != 0 || us != 0 || ns != 0)
				errthrow(E_RANGE, "invalid time");
			o.th = 0;
			z := daysfrom(o.ty, o.tm, o.td) + 1;
			(zy, zm, zd) := civilfrom(z);
			o.ty = zy; o.tm = zm; o.td = zd;
		}
		return o;
	}
	typethrow("cannot convert to PlainDateTime");
	return nil;
}

tdcheckdtpart(s: string)
{
	t := tdstripannot(s);
	has := 0;
	for(i := 0; i < len t; i++)
		if(t[i] == 'T' || t[i] == 't' || t[i] == ' '){
			has = 1;
			break;
		}
	if(has == 0)
		return;
	(a, b, c, h, mi, se, ms, us, ns, ok) := tdparse_dt(t);
	if(!ok)
		errthrow(E_RANGE, "invalid datetime string");
	if(!tdvalid(a, b, c) || h > 23 || mi > 59 || se > 60)
		errthrow(E_RANGE, "invalid datetime");
}

# PlainYearMonth from a property bag (calendar-aware, monthCode allowed)
tdpymv(x: JsRead->V): ref JsRead->Obj
{
	calraw := getprop(x, "calendar");
	if(calraw.tag == JsRead->VSTR && calraw.s == "")
		errthrow(E_RANGE, "empty calendar");
	caly := tdcalinput(x);
	if(caly == "")
		caly = "iso8601";
	yv := getprop(x, "year");
	mv := getprop(x, "month");
	if(yv.tag == JsRead->VUNDEF){
		ev := getprop(x, "era");
		eyv := getprop(x, "eraYear");
		if(ev.tag == JsRead->VSTR && eyv.tag != JsRead->VUNDEF)
			yv = mkint(yv2iso(ev.s, tdint(eyv), caly));
		else
			typethrow("year and month are required");
	}
	if(mv.tag == JsRead->VUNDEF && tdmonthcode(x) <= 0)
		typethrow("year and month are required");
	y := tdyear2iso(tdint(yv), caly);
	mo := 0;
	if(mv.tag != JsRead->VUNDEF){
		if(tdmonthcode(x) > 0 && tdmonthcode(x) != tdint(mv))
			errthrow(E_RANGE, "month and monthCode conflict");
		mo = tdint(mv);
	}else
		mo = tdmonthcode(x);
	refd := 1;
	if(tdcalreal(caly) == 1){
		if(mv.tag == JsRead->VUNDEF && tdmonthcode(x) > 0 &&
		   (caly == "hebrew" || caly == "chinese" ||
		    caly == "dangi")){
			regm := tdmonthcode(x);
			islm := tdmonthcode_isL(x);
			nmm := tchnumof(caly, y, regm, islm);
			if(nmm == 0){
				if(tdreject != 0)
					errthrow(E_RANGE,
					  "leap month does not exist");
				nmm = tdmissmonth(caly, y, regm);
			}
			mo = nmm;
		}
		(iy, im, id) := tdc2i(caly, y, mo, 1);
		y = iy; mo = im; refd = id;
	}
	if(!tdvalidym(y, mo))
		errthrow(E_RANGE, "invalid ISO year-month");
	o := tdnew(TD_PYM);
	o.ty = y; o.tm = mo; o.td = refd;
	o.boxed = caly;
	return o;
}

tdaspym2(v: JsRead->V): ref JsRead->Obj
{
	if(tdis(v, TD_PYM))
		return v.o;
	if(v.tag == JsRead->VSTR){
		tdcheckannots(v.s);
		tdcheckcalannots(v.s);
		tdcheckdtpart(v.s);
		sx := tdstripannot(v.s);
		for(i := 0; i < len sx; i++)
			if(sx[i] == 'T' || sx[i] == 't' || sx[i] == ' '){
				j := i;
				while(j < len sx && sx[j] != '[')
					j++;
				k := j - 1;
				while(k > i && sx[k] == ' ')
					k--;
				if(k > i && (sx[k] == 'Z' || sx[k] == 'z'))
					errthrow(E_RANGE, "UTC designator is not valid for a year-month");
				sx = sx[0:i];
				break;
			}
		sign := 1;
		i0 := 0;
		ylen := 4;
		if(len sx > 0 && (sx[0] == '+' || sx[0] == '-')){
			if(sx[0] == '-')
				sign = -1;
			i0 = 1;
			ylen = 6;
		}
		(y, ky) := tdnum(sx, i0, ylen);
		if(ky != ylen)
			errthrow(E_RANGE, "invalid year-month string");
		y = y * sign;
		if(sign < 0 && y == 0)
			errthrow(E_RANGE, "invalid year-month string");
		i0 += ylen;
		mo := 0;
		dd := 0;
		if(i0 < len sx && sx[i0] == '-'){
			# extended format YYYY-MM[-DD]
			i0++;
			(mm, kmm) := tdnum(sx, i0, 2);
			if(kmm != 2)
				errthrow(E_RANGE, "invalid year-month string");
			mo = mm;
			i0 = i0 + 2;
			if(i0 != len sx){
				if(sx[i0] != '-')
					errthrow(E_RANGE, "invalid year-month string");
				i0++;
				(dd1, kd) := tdnum(sx, i0, 2);
				if(kd != 2 || i0 + 2 != len sx)
					errthrow(E_RANGE, "invalid year-month string");
				if(dd1 < 1 || dd1 > 31)
					errthrow(E_RANGE, "invalid year-month string");
				dd = dd1;
			}
		}else{
			# basic format YYYYMM[DD]
			(mm, kmm) := tdnum(sx, i0, 2);
			if(kmm != 2)
				errthrow(E_RANGE, "invalid year-month string");
			mo = mm;
			i0 = i0 + 2;
			if(i0 != len sx){
				(dd1, kd) := tdnum(sx, i0, 2);
				if(kd != 2 || i0 + 2 != len sx)
					errthrow(E_RANGE, "invalid year-month string");
				if(dd1 < 1 || dd1 > 31)
					errthrow(E_RANGE, "invalid year-month string");
				dd = dd1;
			}
		}
		if(mo < 1 || mo > 12)
			errthrow(E_RANGE, "invalid ISO month");
		ccpy := tdcalinput(v);
		if(ccpy != "" && ccpy != "iso8601" && dd == 0)
			errthrow(E_RANGE, "non-ISO year-month string needs a day");
		dd0 := 1;
		if(dd > 0)
			dd0 = dd;
		dayn := daysfrom(y, mo, dd0);
		if(dayn < daysfrom(-271821, 4, 1) ||
		   dayn > daysfrom(275760, 9, 30))
			errthrow(E_RANGE, "year-month outside the representable range");
		o := tdnew(TD_PYM);
		o.ty = y; o.tm = mo; o.td = 1;
		cc := tdcalinput(v);
		if(cc != "")
			o.boxed = cc;
		return o;
	}
	if(v.tag == JsRead->VOBJ){
		tdcheckcal(getprop(v, "calendar"));
		return tdpymv(v);
	}
	typethrow("cannot convert to PlainYearMonth");
	return nil;
}

tdparse_md(s0: string): (int, int, int)
{
	s := tdstripannot(s0);
	for(i := 0; i < len s; i++)
		if(s[i] == 'T' || s[i] == 't' || s[i] == ' '){
			s = s[0:i];
			break;
		}
	(y, mo, d, ok) := tdparse_date(s);
	if(ok != 0)
		return (mo, d, 1);
	ss := s;
	if((len ss) >= 2 && ss[0] == '-' && ss[1] == '-')
		ss = ss[2:];
	if(len ss == 5 && ss[2] == '-')
		return (int ss[0:2], int ss[3:5], 1);
	if(len ss == 4 && ss[0] >= '0' && ss[0] <= '9' &&
	   ss[1] >= '0' && ss[1] <= '9' &&
	   ss[2] >= '0' && ss[2] <= '9' &&
	   ss[3] >= '0' && ss[3] <= '9')
		return (int ss[0:2], int ss[2:4], 1);
	return (0, 0, 0);
}

tdapmd2(v: JsRead->V): ref JsRead->Obj
{
	if(tdis(v, TD_PMD))
		return v.o;
	if(v.tag == JsRead->VSTR){
		tdcheckannots(v.s);
		tdcheckcalannots(v.s);
		tdcheckdtpart(v.s);
		(mo0, d0, ok0) := tdparse_md(v.s);
		if(ok0 == 0)
			errthrow(E_RANGE, "invalid month-day string");
		o := tdnew(TD_PMD);
		o.ty = 1972; o.tm = mo0; o.td = d0;
		ccp := tdcalinput(v);
		if(ccp != "")
			o.boxed = ccp;
		return o;
	}
	if(v.tag == JsRead->VOBJ){
		calp := tdcalinput(v);
		if(calp == "")
			calp = "iso8601";
		mo := tdmonthcode(v);
		mv := getprop(v, "month");
		if(mv.tag != JsRead->VUNDEF){
			if(mo > 0 && mo != tdint(mv))
				errthrow(E_RANGE, "month and monthCode conflict");
			mo = tdint(mv);
		}
		dv := getprop(v, "day");
		if(dv.tag == JsRead->VUNDEF || mo <= 0)
			typethrow("month and day are required");
		d := tdint(dv);
		ry := 1972;
		yv := getprop(v, "year");
		if(yv.tag != JsRead->VUNDEF)
			ry = tdint(yv);
		if(tdreject != 0){
			if(!tdvalid(ry, mo, d))
				errthrow(E_RANGE, "invalid month-day");
		}else{
			if(mo < 1) mo = 1;
			if(mo > 12) mo = 12;
			if(d < 1) d = 1;
			dim := tddim(ry, mo);
			if(d > dim) d = dim;
		}
		o := tdnew(TD_PMD);
		o.ty = 1972; o.tm = mo; o.td = d;
		o.boxed = calp;
		return o;
	}
	typethrow("cannot convert to PlainMonthDay");
	return nil;
}

# does an ISO offset (rounded to the minute when written without seconds)
# agree with the offset in force in zone at instant usec?
tdzoffsalign(zone: string, offsec: int, hass: int, usec: big): int
{
	zoff := tzoffsetat(zone, usec);
	if(hass != 0)
		return offsec == zoff;
	return int tdroundto(big zoff, big 60, "halfExpand") == offsec;
}

# find the instant for a wall time whose zone offset matches offsec: an
# ambiguous wall time may map to either side of a transition.
tzinstmatch(zone: string, wall: big, offsec: int, hass: int): (big, int)
{
	o1 := tzoffsetat(zone, wall - big 86400);
	o2 := tzoffsetat(zone, wall + big 86400);
	o3 := tzoffsetat(zone, wall);
	o4 := tzoffsetat(zone, wall - big 1800);
	o5 := tzoffsetat(zone, wall + big 1800);
	offs := array[5] of int;
	offs[0] = o1; offs[1] = o2; offs[2] = o3;
	offs[3] = o4; offs[4] = o5;
	for(i := 0; i < 5; i++){
		cand := wall - big offs[i];
		if(tzoffsetat(zone, cand) != offs[i])
			continue;
		if(tdzoffsalign(zone, offsec, hass, cand) != 0)
			return (cand, 1);
	}
	return (big 0, 0);
}

# resolve a zoned date-time string that may carry an ISO offset: the wall
# time is interpreted in the bracket zone and the offset is only checked.
tdzstrresolve(sx: string, zone: string, ofsopt: string, had: int,
              fsec0: big): big
{
	wall := fsec0;
	offsec := 0;
	hass := 0;
	zflag := 0;
	if(had != 0){
		osp := -1;
		ost := 10;
		for(si := 0; si < len sx; si++)
			if(sx[si] == 'T' || sx[si] == 't' || sx[si] == ' '){
				ost = si + 1;
				break;
			}
		for(i := ost; i < len sx; i++)
			if(sx[i] == '+' || sx[i] == '-'){
				osp = i;
				break;
			}
		if(osp < 0)
			zflag = 1;
		else{
			(ov, ook) := tdparse_offset(sx[osp:]);
			if(ook == 0)
				errthrow(E_RANGE, "invalid offset");
			offsec = ov;
			if(len sx[osp:] > 6)
				hass = 1;
			wall = fsec0 + big offsec;
		}
	}
	if(wall < -big 86400000000000 || wall > big 86400000000000)
		errthrow(E_RANGE,
			"wall-clock time is outside the representable range");
	if(had != 0 && zflag != 0)
		return fsec0;
	if(ofsopt == "use")
		return fsec0;
	(fz, foff) := tzfixed(zone);
	if(fz != 0){
		if(had == 0){
			(w0, o0) := tzutc(zone, wall);
			return w0;
		}
		if(ofsopt == "ignore"){
			(w4, o4) := tzutc(zone, wall);
			return w4;
		}
		if(tdzoffsalign(zone, offsec, hass, fsec0) == 0){
			if(ofsopt == "prefer"){
				(w5, o5) := tzutc(zone, wall);
				return w5;
			}
			errthrow(E_RANGE, "offset does not match time zone");
		}
		(w2, o2) := tzutc(zone, wall);
		if(w2 != fsec0){
			if(ofsopt == "prefer"){
				(w6, o6) := tzutc(zone, wall);
				return w6;
			}
			errthrow(E_RANGE,
				"offset does not match time zone");
		}
		return fsec0;
	}
	(usec, uoff) := tzutc(zone, wall);
	if(had == 0 || ofsopt == "ignore")
		return usec;
	if(ofsopt == "reject"){
		if(tdzoffsalign(zone, offsec, hass, usec) != 0)
			return usec;
		(mt, mok) := tzinstmatch(zone, wall, offsec, hass);
		if(mok != 0)
			return mt;
		errthrow(E_RANGE, "offset does not match time zone");
	}
	(mp, mok2) := tzinstmatch(zone, wall, offsec, hass);
	if(mok2 != 0)
		return mp;
	return usec;
}

# relativeTo conversion for Duration.round/total/compare: a string or bag
# with a bracket time-zone annotation becomes a zoned start point.
tdrelparse(rel: JsRead->V): ref JsRead->Obj
{
	if(rel.tag == JsRead->VOBJ){
		if(rel.o.cls == TD_ZDT || rel.o.cls == TD_DATETIME)
			return rel.o;
		if(rel.o.cls == TD_PDATE){
			d := tdnew(TD_DATETIME);
			d.ty = rel.o.ty; d.tm = rel.o.tm; d.td = rel.o.td;
			d.boxed = tdcalv(rel.o);
			return d;
		}
	}
	if(rel.tag == JsRead->VSTR){
		sx := rel.s;
		lb := -1;
		for(i := 0; i < len sx; i++)
			if(sx[i] == '['){
				lb = i;
				break;
			}
		if(lb >= 0){
			an := sx[lb+1:];
			eq := 0;
			for(k := 0; k < len an; k++)
				if(an[k] == '='){
					eq = 1;
					break;
				}
			if(eq == 0)
				return tdaszdt(rel, "UTC");
		}
		return tdaspdt(rel);
	}
	if(rel.tag == JsRead->VOBJ){
		zv := getprop(rel, "timeZone");
		if(zv.tag != JsRead->VUNDEF)
			return tdaszdt(rel, "UTC");
		return tdaspdt(rel);
	}
	typethrow("invalid relativeTo");
	return nil;
}

tdaszdt(v: JsRead->V, zone0: string): ref JsRead->Obj
{
	if(tdis(v, TD_ZDT))
		return v.o;
	if(v.tag == JsRead->VSTR){
		sx := v.s;
		zone := "";
		ccal := "";
		apos := -1;
		for(i := 0; i < len sx; i++)
			if(sx[i] == '['){
				apos = i;
				break;
			}
		if(apos >= 0){
			anns := array[32] of string;
			na := 0;
			j := apos;
			while(j < len sx){
				if(sx[j] != '[')
					break;
				k := j + 1;
				while(k < len sx && sx[k] != ']')
					k++;
				if(k >= len sx)
					errthrow(E_RANGE, "invalid annotation");
				if(na < len anns){
					anns[na] = sx[j+1:k];
					na++;
				}
				j = k + 1;
			}
			if(j != len sx)
				errthrow(E_RANGE, "invalid annotation");
			sx = sx[0:apos];
			ncal := 0;
			ntz := 0;
			critcal := 0;
			firstcal := "";
			for(ai := 0; ai < na; ai++){
				ann := anns[ai];
				crit := 0;
				if(len ann > 0 && ann[0] == '!'){
					crit = 1;
					ann = ann[1:];
				}
				if(len ann >= 5 && ann[0:5] == "u-ca="){
					ncal++;
					if(crit != 0)
						critcal = 1;
					if(firstcal == "")
						firstcal = ann[5:];
					continue;
				}
				eq := 0;
				for(bi := 0; bi < len ann; bi++)
					if(ann[bi] == '='){
						eq = 1;
						break;
					}
				if(eq != 0){
					kx := 0;
					for(bi = 0; bi < len ann; bi++){
						if(ann[bi] == '=')
							break;
						c2 := ann[bi];
						if((c2 >= 'a' && c2 <= 'z') ||
						   (c2 >= '0' && c2 <= '9') ||
						   c2 == '-' || c2 == '_'){
							kx++;
							continue;
						}
						errthrow(E_RANGE, "annotation keys must be lowercase");
					}
					kx = kx;
					if(crit != 0)
						errthrow(E_RANGE, "unknown critical annotation");
					continue;
				}
				ntz++;
				if(ntz > 1)
					errthrow(E_RANGE, "multiple time zone annotations");
				tdchecktz(mkstr(ann));
				zone = ann;
			}
			if(ncal > 1 && critcal != 0)
				errthrow(E_RANGE, "multiple calendar annotations");
			if(firstcal != ""){
				tdcheckcal(mkstr(firstcal));
				ccal = firstcal;
			}
		}
		had := tdhasoff(sx);
		hastime := 0;
		for(ti := 0; ti < len sx; ti++)
			if(sx[ti] == 'T' || sx[ti] == 't' || sx[ti] == ' ')
				hastime = 1;
		sec: big;
		nsec: int;
		ok: int;
		if(hastime == 0){
			(y0, mo0, d0, okd) := tdparse_date(sx);
			if(okd == 0 || !tdvalid(y0, mo0, d0))
				errthrow(E_RANGE, "invalid zoned datetime string");
			sec = big daysfrom(y0, mo0, d0) * big 86400;
			nsec = 0;
			ok = 1;
			had = 0;
		}else{
			(sec, nsec, ok) = tdparse_instant(sx, 0);
			if(!ok)
				errthrow(E_RANGE, "invalid zoned datetime string");
		}
		if(zone == "")
			errthrow(E_RANGE, "timeZone is required");
		tdchecktz(mkstr(zone));
		sec = tdzstrresolve(sx, zone, "reject", had, sec);
		o := tdnew(TD_ZDT);
		o.tsec = sec; o.tnsec = nsec;
		o.tstr = zone;
		if(ccal != ""){
			fcc := tdcalcanon(ccal);
			if(fcc != "iso8601")
				o.boxed = fcc;
		}
		tdzdt_fill(o);
		return o;
	}
	if(v.tag == JsRead->VOBJ){
		ev := getprop(v, "epochNanoseconds");
		if(ev.tag == JsRead->VBIG){
			tdcheckcal(getprop(v, "calendar"));
			zv := getprop(v, "timeZone");
			if(zv.tag != JsRead->VSTR)
				typethrow("timeZone must be a string");
			if(zv.s == "")
				errthrow(E_RANGE, "invalid time zone");
			zid1 := tdtzid(zv);
			(esec, ensec) := v2ep(ev);
			tdvalidsec(esec);
			o := tdnew(TD_ZDT);
			o.tsec = esec; o.tnsec = ensec;
			o.tstr = zid1;
			ccb1 := tdcalinput(v);
			if(ccb1 != "" && ccb1 != "iso8601")
				o.boxed = ccb1;
			tdzdt_fill(o);
			return o;
		}
		tdcheckcal(getprop(v, "calendar"));
		zv := getprop(v, "timeZone");
		if(zv.tag != JsRead->VSTR)
			typethrow("timeZone must be a string");
		if(zv.s == "")
			errthrow(E_RANGE, "invalid time zone");
		zone := tdtzid(zv);
		offv := getprop(v, "offset");
		if(offv.tag != JsRead->VUNDEF){
			if(offv.tag != JsRead->VSTR)
				typethrow("offset must be a string");
			if(tdvalidoff(offv.s) == 0)
				errthrow(E_RANGE, "invalid offset");
		}
		p := tdaspdt(v);
		(lsec2, lnsec2) := tdmkep(daysfrom(p.ty, p.tm, p.td),
			p.th, p.tmi, p.ts, p.tms, p.tus, p.tns, 0);
		(esec2, off2) := tzutc(zone, lsec2);
		ensec2 := lnsec2;
		if(offv.tag == JsRead->VSTR){
			(ov2, ook2) := tdparse_offset(offv.s);
			if(ook2 == 0)
				errthrow(E_RANGE, "invalid offset");
			zoo2 := tzoffsetat(zone, esec2);
			if(ov2 != zoo2)
				errthrow(E_RANGE,
					"offset does not match time zone");
		}
		tdvalidsec(esec2);
		o := tdnew(TD_ZDT);
		o.tsec = esec2; o.tnsec = ensec2;
		o.tstr = zone;
		ccb2 := tdcalinput(v);
		if(ccb2 != "" && ccb2 != "iso8601")
			o.boxed = ccb2;
		tdzdt_fill(o);
		return o;
	}
	typethrow("cannot convert to ZonedDateTime");
	return nil;
}

tdcodeof(cal: string, y: int, v: JsRead->V): int
{
	reg := tdmonthcode(v);
	if(reg <= 0)
		return -1;
	isl := tdmonthcode_isL(v);
	r := tchnumof(cal, y, reg, isl);
	if(r == 0){
		if(tdreject != 0)
			errthrow(E_RANGE, "leap month does not exist");
		r = tdmissmonth(cal, y, reg);
	}
	return r;
}

tdasdate(v: JsRead->V): ref JsRead->Obj
{
	rejlocal := tdreject;
	if(tdis(v, TD_PDATE))
		return v.o;
	ov := 1;
	if(v.tag == JsRead->VSTR){
		tdcheckannots(v.s);
		tdnouz(v.s);
		tdcheckcalannots(v.s);
		tdcheckdtpart(v.s);
		ds := tdstripannot(v.s);
		for(i := 0; i < len ds; i++)
			if(ds[i] == 'T' || ds[i] == 't' || ds[i] == ' '){
				ds = ds[0:i];
				break;
			}
		(y, mo, d, ok) := tdparse_date(ds);
		if(!ok)
			errthrow(E_RANGE, "invalid date string");
		if(!tdvalidiso(y, mo, d))
			errthrow(E_RANGE, "invalid ISO date");
		o := tdnew(TD_PDATE);
		o.ty = y; o.tm = mo; o.td = d;
		cv0 := tdcalinput(v);
		if(cv0 != "")
			o.boxed = cv0;
		return o;
	}
	if(v.tag == JsRead->VOBJ){
		tdcheckcal(getprop(v, "calendar"));
		yv := getprop(v, "year");
		mv := getprop(v, "month");
		dv := getprop(v, "day");
		cal0 := tdcalinput(v);
		if(cal0 == "")
			cal0 = "iso8601";
		if((cal0 == "chinese" || cal0 == "dangi") &&
		   getprop(v, "era").tag != JsRead->VUNDEF &&
		   getprop(v, "year").tag == JsRead->VUNDEF)
			typethrow("calendar does not support eras");
		y: int;
		if(yv.tag == JsRead->VUNDEF){
			ev := getprop(v, "era");
			eyv := getprop(v, "eraYear");
			if(cal0 == "iso8601")
				typethrow("calendar does not support eras");
			if(ev.tag == JsRead->VSTR && eyv.tag != JsRead->VUNDEF){
				ey := tdint(eyv);
				era := ev.s;
				y = yv2iso(era, ey, cal0);
			}else
				typethrow("year and day are required");
		}else{
			y = tdyear2iso(tdint(yv), cal0);
			eev := getprop(v, "era");
			if(eev.tag == JsRead->VSTR && tdhascaleras(cal0) != 0 &&
			   tderaok(eev.s, cal0) == 0)
				errthrow(E_RANGE, "invalid era");
		}
		if(dv.tag == JsRead->VUNDEF)
			typethrow("year and day are required");
		mo := 0;
		usedcode := 0;
		mcode := tdmonthcode(v);
		mcleap := tdmonthcode_isL(v);
		if(mcode > 0 && (mcode > tdmaxmonth(cal0) ||
		   (mcleap != 0 && tdleapcal(cal0) == 0)))
			errthrow(E_RANGE, "invalid monthCode");
		if(mv.tag != JsRead->VUNDEF)
			mo = tdint(mv);
		else{
			mo = mcode;
			usedcode = 1;
		}
		if(mo <= 0)
			typethrow("month is required");
		if(mv.tag != JsRead->VUNDEF && tdmonthcode(v) > 0){
			cnum := tchnumof(cal0, y, tdmonthcode(v),
				tdmonthcode_isL(v));
			if(cnum != mo)
				errthrow(E_RANGE, "month and monthCode conflict");
		}
		d := tdint(dv);
		if(tdcalreal(cal0) == 1){
			if(usedcode != 0 && (cal0 == "hebrew" ||
			   cal0 == "chinese" || cal0 == "dangi")){
				(reg0, isl0) := (mo, tdmonthcode_isL(v));
				mo = tchnumof(cal0, y, reg0, isl0);
				if(mo == 0){
					if(tdreject != 0)
						errthrow(E_RANGE, "leap month does not exist");
					mo = tdmissmonth(cal0, y, reg0);
				}
			}
			mpy0 := tdcalmonthsy(cal0, y);
			if(tdreject != 0){
				if(mo < 1 || mo > mpy0)
					errthrow(E_RANGE, "invalid date");
				if(d < 1 || d > tdcaldim(cal0, y, mo))
					errthrow(E_RANGE, "invalid date");
			}else{
				if(mo < 1) mo = 1;
				if(mo > mpy0) mo = mpy0;
				if(d < 1) d = 1;
				dim0 := tdcaldim(cal0, y, mo);
				if(d > dim0) d = dim0;
			}
			(y, mo, d) = tdc2i(cal0, y, mo, d);
		}
		if(!tdvalidiso(y, mo, d)){
			if(rejlocal != 0)
				errthrow(E_RANGE, "invalid ISO date");
			(y, mo, d) = tdclampdate(y, mo, d);
			if(!tdvalidiso(y, mo, d))
				errthrow(E_RANGE, "invalid ISO date");
		}
		o := tdnew(TD_PDATE);
		o.ty = y; o.tm = mo; o.td = d;
		cv1 := tdcalinput(v);
		if(cv1 != "")
			o.boxed = cv1;
		return o;
	}
	typethrow("cannot convert to PlainDate");
	return nil;
}

tdambigtime(s: string): int
{
	allnum := 1;
	for(i := 0; i < len s; i++)
		if(s[i] < '0' || s[i] > '9')
			allnum = 0;
	if((len s) == 4 && allnum != 0){
		mm := int s[0:2];
		dd := int s[2:4];
		if(mm >= 1 && mm <= 12 && dd >= 1 && dd <= tddim(2000, mm))
			return 1;
		return 0;
	}
	if((len s) == 6 && allnum != 0){
		mm := int s[4:6];
		if(mm >= 1 && mm <= 12)
			return 1;
		return 0;
	}
	if((len s) == 5 && s[2] == '-'){
		mm := int s[0:2];
		dd := int s[3:5];
		if(mm >= 1 && mm <= 12 && dd >= 1 && dd <= tddim(2000, mm))
			return 1;
		return 0;
	}
	if((len s) == 7 && s[4] == '-'){
		mm := int s[5:7];
		if(mm >= 1 && mm <= 12)
			return 1;
		return 0;
	}
	return 0;
}

tdcheckdatepart(s: string)
{
	t := tdstripannot(s);
	# find a date prefix ending at T (or the whole string if date-like)
	cut := -1;
	for(i := 0; i < len t; i++)
		if(t[i] == 'T' || t[i] == 't' || t[i] == ' '){
			cut = i;
			break;
		}
	if(cut <= 0)
		return;
	dpart := t[0:cut];
	if((len dpart) < 8 || dpart[0] == ':')
		return;
	(y, mo, d, h, mi, se, ms, us, ns, ok) := tdparse_dt(t);
	if(!ok)
		errthrow(E_RANGE, "invalid date string");
	if(!tdvalid(y, mo, d) || h > 23 || mi > 59 || se > 60)
		errthrow(E_RANGE, "invalid date");
}

tdastime(v: JsRead->V): ref JsRead->Obj
{
	if(tdis(v, TD_PTIME))
		return v.o;
	if(v.tag == JsRead->VSTR){
		tdcheckannots(v.s);
		tdnouz(v.s);
		tdcheckdatepart(v.s);
		i: int;
		hadt := 0;
		t := tdstripannot(v.s);
		for(;;){
			if(len t == 0 || t[len t-1] != ']')
				break;
			lb := -1;
			for(j := len t - 1; j >= 0; j--)
				if(t[j] == '['){
					lb = j;
					break;
				}
			if(lb < 0)
				break;
			t = t[0:lb];
		}
		for(i = 0; i < len t; i++)
			if(t[i] == 'T' || t[i] == 't' || t[i] == ' '){
				t = t[i+1:];
				hadt = 1;
				break;
			}
		if(len t > 0 && (t[len t-1] == 'Z' || t[len t-1] == 'z'))
			t = t[0:len t-1];
		for(i = 1; i < len t; i++)
			if(t[i] == '+' || t[i] == '-'){
				if(tdvalidoff(t[i:]) == 0)
					errthrow(E_RANGE, "invalid time string");
				t = t[0:i];
				break;
			}
		if(hadt == 0 && tdambigtime(t) != 0)
			errthrow(E_RANGE, "ambiguous time string");
		(h, mi, se, ms, us, ns, ok) := tdparse_time(t);
		if(!ok)
			errthrow(E_RANGE, "invalid time string");
		if(h < 0 || h > 23 || mi > 59 || se > 60)
			errthrow(E_RANGE, "invalid time");
		if(se == 60)
			se = 59;
		o := tdnew(TD_PTIME);
		o.th = h; o.tmi = mi; o.ts = se; o.tms = ms; o.tus = us; o.tns = ns;
		return o;
	}
	if(v.tag == JsRead->VOBJ){
		any := 0;
		h := tdobjint(v, "hour", 0);
		mi := tdobjint(v, "minute", 0);
		se := tdobjint(v, "second", 0);
		ms := tdobjint(v, "millisecond", 0);
		us := tdobjint(v, "microsecond", 0);
		ns := tdobjint(v, "nanosecond", 0);
		if(getprop(v, "hour").tag != JsRead->VUNDEF ||
		   getprop(v, "minute").tag != JsRead->VUNDEF ||
		   getprop(v, "second").tag != JsRead->VUNDEF ||
		   getprop(v, "millisecond").tag != JsRead->VUNDEF ||
		   getprop(v, "microsecond").tag != JsRead->VUNDEF ||
		   getprop(v, "nanosecond").tag != JsRead->VUNDEF)
			any = 1;
		if(!any)
			typethrow("no time fields");
		if(h < 0) h = 0; if(h > 23) h = 23;
		if(mi < 0) mi = 0; if(mi > 59) mi = 59;
		if(se < 0) se = 0; if(se > 59) se = 59;
		if(ms < 0) ms = 0; if(ms > 999) ms = 999;
		if(us < 0) us = 0; if(us > 999) us = 999;
		if(ns < 0) ns = 0; if(ns > 999) ns = 999;
		o := tdnew(TD_PTIME);
		o.th = h; o.tmi = mi; o.ts = se; o.tms = ms; o.tus = us; o.tns = ns;
		return o;
	}
	typethrow("cannot convert to PlainTime");
	return nil;
}

# ---------- minimal regular expressions ----------

RX_MAX: con 1024;
rxkind: array of int;
rxch: array of int;
rxneg: array of int;
rxset: array of string;
rxmin: array of int;
rxmax: array of int;
rxlazy: array of int;
rxsave: array of int;
rxend: array of int;
rxng: int;
rxgstack: array of int;
rxgsn: int;
rxnogroup: int;
rxgnames: array of string;
rxraw: array of string;		# raw text of a \k<name> escape
rxnnames: int;
rxoff: array of int;		# range list offset per class node
rxcnt: array of int;		# range count per class node
rxbounds: array of int;		# flat (first,last) code point pairs
rxbn: int;
rxadv: int;			# bytes consumed by the last rxatom
rxcoff: int;			# range list produced by the last rxclass
rxcntv: int;
rxcneg: int;

# atom and global-slot caches for the interpreter hot path
GCMAX: con 65536;
atomcache: array of string;
atomowner: array of ref JsRead->R;
gcaslot: array of int;
gcagen: array of int;
gggen: int;
rxpbytes: array of byte;	# /lib/regexprops contents
rxpsz: int;
rxpnames: array of string;
rxpoffs: array of int;
rxpcnts: array of int;
rxpn: int;
rxploaded: int;
rxpstart: array of int;
rxpend: array of int;
rxnparts: int;
rxlimit: int;
rxn: int;
rxflags: int;

# get RegExp.prototype.flags by reading the individual flag properties
regflagsstr(rv: JsRead->V): string
{
	out := "";
	if(truthy(getprop(rv, "hasIndices")))
		out += "d";
	if(truthy(getprop(rv, "global")))
		out += "g";
	if(truthy(getprop(rv, "ignoreCase")))
		out += "i";
	if(truthy(getprop(rv, "multiline")))
		out += "m";
	if(truthy(getprop(rv, "dotAll")))
		out += "s";
	if(truthy(getprop(rv, "unicode")))
		out += "u";
	if(truthy(getprop(rv, "unicodeSets")))
		out += "v";
	if(truthy(getprop(rv, "sticky")))
		out += "y";
	return out;
}

rxflagsstr(bits: int): string
{
	out := "";
	if(bits & 64) out += "d";
	if(bits & 1) out += "g";
	if(bits & 2) out += "i";
	if(bits & 4) out += "m";
	if(bits & 8) out += "s";
	if(bits & 16) out += "u";
	if(bits & 128) out += "v";
	if(bits & 32) out += "y";
	return out;
}

rxpload(): int
{
	if(rxploaded != 0)
		return rxploaded == 1;
	rxploaded = -1;
	fd := sys->open("/lib/regexprops", Sys->OREAD);
	if(fd == nil)
		return 0;
	all := array[1048576] of byte;
	sz := sys->pread(fd, all, len all, big 0);
	if(sz <= 8)
		return 0;
	if(all[0] != byte 'R' || all[1] != byte 'X' ||
	   all[2] != byte 'P' || all[3] != byte '1')
		return 0;
	be := array[4] of int;
	rd32 := 0;
	n := 0;
	for(k := 0; k < 4; k++)
		n = (n << 8) | int all[4+k];
	if(n <= 0 || n > 100000)
		return 0;
	names := array[n] of string;
	offs := array[n] of int;
	cnts := array[n] of int;
	p := 8;
	for(i := 0; i < n; i++){
		if(p + 2 > sz)
			return 0;
		nl := (int all[p] << 8) | int all[p+1];
		p += 2;
		if(nl <= 0 || p + nl + 4 > sz)
			return 0;
		names[i] = string all[p:p+nl];
		p += nl;
		offs[i] = (int all[p] << 24) | (int all[p+1] << 16) |
			(int all[p+2] << 8) | int all[p+3];
		p += 4;
		o := offs[i];
		if(o < 0 || o + 4 > sz)
			return 0;
		cnts[i] = (int all[o] << 24) | (int all[o+1] << 16) |
			(int all[o+2] << 8) | int all[o+3];
	}
	rxpnames = names;
	rxpoffs = offs;
	rxpcnts = cnts;
	rxpn = n;
	rxpbytes = all;
	rxpsz = sz;
	rxploaded = 1;
	return 1;
}

# read the ranges of property name into rxbounds; returns (off, count)
rxplookup(name: string): (int, int)
{
	if(!rxpload())
		return (0, 0);
	for(i := 0; i < rxpn; i++){
		if(rxpnames[i] == name){
			cnt := rxpcnts[i];
			if(rxbn + cnt * 2 > len rxbounds)
				return (0, 0);
			off := rxbn;
			p := rxpoffs[i] + 4;
			if(p + cnt * 8 > rxpsz)
				return (0, 0);
			for(k := 0; k < cnt; k++){
				rxbounds[rxbn++] =
					(int rxpbytes[p] << 24) |
					(int rxpbytes[p+1] << 16) |
					(int rxpbytes[p+2] << 8) |
					int rxpbytes[p+3];
				p += 4;
				rxbounds[rxbn++] =
					(int rxpbytes[p] << 24) |
					(int rxpbytes[p+1] << 16) |
					(int rxpbytes[p+2] << 8) |
					int rxpbytes[p+3];
				p += 4;
			}
			return (off, cnt);
		}
	}
	return (0, 0);
}

# decode one UTF-8 code point at pos
rxcp(text: string, pos: int): (int, int)
{
	# strings hold code points, so a position is one code point
	return (int text[pos], 1);
}

rxinrange(ai: int, cp: int): int
{
	off := rxoff[ai];
	cnt := rxcnt[ai];
	lo := 0;
	hi := cnt - 1;
	while(lo <= hi){
		mid := (lo + hi) / 2;
		if(cp < rxbounds[off+mid*2])
			hi = mid - 1;
		else if(cp > rxbounds[off+mid*2+1])
			lo = mid + 1;
		else
			return 1;
	}
	return 0;
}

rxislower(c: int): int
{
	if(c >= 'A' && c <= 'Z')
		return c + 32;
	return c;
}

rxadd(kind: int, ch: int, neg: int, set: string, mn: int, mx: int)
{
	if(rxn >= RX_MAX)
		return;
	rxkind[rxn] = kind;
	rxch[rxn] = ch;
	rxneg[rxn] = neg;
	rxset[rxn] = set;
	rxmin[rxn] = mn;
	rxmax[rxn] = mx;
	rxlazy[rxn] = 0;
	rxoff[rxn] = 0;
	rxcnt[rxn] = 0;
	rxn++;
}

rxhex(c: int): int
{
	if(c >= '0' && c <= '9') return c - '0';
	if(c >= 'a' && c <= 'f') return c - 'a' + 10;
	if(c >= 'A' && c <= 'F') return c - 'A' + 10;
	return -1;
}

# decode an escape; i points at the character after the backslash
rxesc(s: string, i: int): (int, int)
{
	e := int s[i];
	nx := i + 1;
	if(e == 'n') return ('\n', nx);
	if(e == 't') return ('\t', nx);
	if(e == 'r') return ('\r', nx);
	if(e == 'f') return ('\f', nx);
	if(e == 'v') return (11, nx);
	if(e == '0') return (0, nx);
	if(e == 'b') return (8, nx);
	if(e == 'x' && i + 2 < len s){
		h1 := rxhex(int s[i+1]);
		h2 := rxhex(int s[i+2]);
		if(h1 >= 0 && h2 >= 0)
			return (h1 * 16 + h2, i + 3);
	}
	if(e == 'u'){
		if(i + 1 < len s && s[i+1] == '{'){
			v := 0;
			j := i + 2;
			ok := 0;
			while(j < len s && s[j] != '}'){
				h := rxhex(int s[j]);
				if(h < 0) break;
				v = v * 16 + h;
				j++;
				ok = 1;
			}
			if(ok != 0 && j < len s && s[j] == '}')
				return (v, j + 1);
		}else if(i + 4 < len s){
			v := 0;
			ok := 1;
			for(j := 1; j <= 4; j++){
				h := rxhex(int s[i+j]);
				if(h < 0){ ok = 0; break; }
				v = v * 16 + h;
			}
			if(ok != 0)
				return (v, i + 5);
		}
	}
	return (e, nx);
}

rxclass(s: string, i: int): (string, int)
{
	k: int;
	coff := -1;
	ccnt := 0;
	set := "";
	for(k = 0; k < 128; k++)
		set += "0";
	i++;
	neg := 0;
	if(i < len s && s[i] == '^'){
		neg = 1;
		i++;
	}
	first := 1;
	prev := -1;
	while(i < len s && (s[i] != ']' || first)){
		first = 0;
		c := int s[i];
		if(c == '\\' && i + 1 < len s){
			i++;
			if((int s[i] == 'p' || int s[i] == 'P') &&
			   i + 1 < len s && s[i+1] == '{'){
				j := i + 2;
				nm := "";
				while(j < len s && s[j] != '}'){
					nm += s[j:j+1];
					j++;
				}
				if(j < len s)
					j++;
				(pof, pcn) := rxplookup(nm);
				if(coff < 0)
					coff = pof;
				ccnt += pcn;
				if(int s[i] == 'P')
					neg = !neg;
				i = j;
				continue;
			}
			(e, ei) := rxesc(s, i);
			if(e == 'd' || e == 'D'){
				for(k = '0'; k <= '9'; k++)
					set[k] = '1';
				if(e == 'D') neg = !neg;
			}else if(e == 'w' || e == 'W'){
				for(k = 'a'; k <= 'z'; k++) set[k] = '1';
				for(k = 'A'; k <= 'Z'; k++) set[k] = '1';
				for(k = '0'; k <= '9'; k++) set[k] = '1';
				set['_'] = '1';
				if(e == 'W') neg = !neg;
			}else if(e == 's' || e == 'S'){
				set[' '] = '1'; set['\t'] = '1'; set['\n'] = '1';
				set['\r'] = '1'; set['\f'] = '1'; set['\v'] = '1';
				if(e == 'S') neg = !neg;
			}else{
				if(e == 'n') e = '\n';
				else if(e == 't') e = '\t';
				else if(e == 'r') e = '\r';
				if(e < 128)
					set[e] = '1';
				else{
					if(coff < 0)
						coff = rxbn;
					rxbounds[rxbn++] = e;
					rxbounds[rxbn++] = e;
					ccnt++;
				}
				prev = e;
			}
			i = ei - 1;
		}else if(c == '-' && prev >= 0 && i + 1 < len s && s[i+1] != ']'){
			i++;
			hi := int s[i];
			if(hi == '\\' && i + 1 < len s){
				i++;
				(hi, hi2) := rxesc(s, i);
				i = hi2 - 1;
			}
			if(prev < 128 && hi < 128)
				for(k = prev; k <= hi; k++)
					set[k] = '1';
			else{
				if(coff < 0)
					coff = rxbn;
				rxbounds[rxbn++] = prev;
				rxbounds[rxbn++] = hi;
				ccnt++;
			}
			prev = -1;
		}else if(c < 128){
			set[c] = '1';
			prev = c;
		}else{
			(cp, adv) := rxcp(s, i);
			if(coff < 0)
				coff = rxbn;
			rxbounds[rxbn++] = cp;
			rxbounds[rxbn++] = cp;
			ccnt++;
			i += adv - 1;
			prev = -1;
		}
		i++;
	}
	if(i < len s && s[i] == ']')
		i++;
	rxcoff = coff;
	rxcntv = ccnt;
	rxcneg = neg;
	return (set, i);
}

rxaddpart(start: int, e: int)
{
	na := array[rxnparts + 1] of int;
	nb := array[rxnparts + 1] of int;
	for(i := 0; i < rxnparts; i++){
		na[i] = rxpstart[i];
		nb[i] = rxpend[i];
	}
	na[rxnparts] = start;
	nb[rxnparts] = e;
	rxpstart = na;
	rxpend = nb;
	rxnparts++;
}

# split a pattern at top-level '|' (outside groups/classes/escapes)
rxtopsplit(p: string, arr: array of string): int
{
	st := 0;
	d := 0;
	b := 0;
	i := 0;
	n := 0;
	while(i <= len p){
		c := 0;
		if(i < len p)
			c = int p[i];
		if(i < len p && c == '\\'){
			i += 2;
			continue;
		}
		if(b){
			if(c == ']')
				b = 0;
			i++;
			continue;
		}
		if(c == '['){
			b = 1;
			i++;
			continue;
		}
		if(c == '(')
			d++;
		else if(c == ')')
			d--;
		if((c == '|' && d == 0) || i == len p){
			if(n < len arr)
				arr[n++] = p[st:i];
			st = i + 1;
		}
		i++;
	}
	return n;
}

rxhasalt(p: string): int
{
	b := 0;
	i := 0;
	while(i < len p){
		c := int p[i];
		if(c == '\\'){
			i += 2;
			continue;
		}
		if(b){
			if(c == ']')
				b = 0;
			i++;
			continue;
		}
		if(c == '['){
			b = 1;
			i++;
			continue;
		}
		if(c == '|')
			return 1;
		i++;
	}
	return 0;
}

# first group whose body has a top-level '|': (found, prefix, inner, suffix)
rxaltfind(p: string): (int, string, string, string)
{
	i := 0;
	while(i < len p){
		c := int p[i];
		if(c == '\\'){
			i += 2;
			continue;
		}
		if(c == '['){
			i++;
			while(i < len p && int p[i] != ']'){
				if(int p[i] == '\\')
					i++;
				i++;
			}
			i++;
			continue;
		}
		if(c == '('){
			(inner, end) := rxgroup(p, i);
			i = end;
			continue;
		}
		i++;
	}
	return (0, "", "", "");
}

# expand alternations into plain alternatives
rxvariants(pat: string): (array of string, int)
{
	out := array[128] of string;
	work := array[512] of string;
	nw := 0;
	no := 0;
	if(nw < len work)
		work[nw++] = pat;
	while(nw > 0){
		nw--;
		p := work[nw];
		parts := array[128] of string;
		np := rxtopsplit(p, parts);
		if(np > 1){
			for(k := np - 1; k >= 0; k--)
				if(nw < len work)
					work[nw++] = parts[k];
			continue;
		}
		(found, pre, inner, post) := rxaltfind(p);
		if(!found){
			if(no < len out)
				out[no++] = p;
			continue;
		}
		iparts := array[128] of string;
		ni := rxtopsplit(inner, iparts);
		for(k := ni - 1; k >= 0; k--)
			if(nw < len work)
				work[nw++] = pre + "(" + iparts[k] + ")" + post;
	}
	return (out, no);
}

# length of a valid {n}/{n,}/{n,m} quantifier starting at i, else 0
rxqlen(pat: string, i: int): int
{
	if(i >= len pat || pat[i] != '{')
		return 0;
	j := i + 1;
	nd := 0;
	minv := big 0;
	while(j < len pat && pat[j] >= '0' && pat[j] <= '9'){
		minv = minv * big 10 + big int (pat[j] - '0');
		j++;
		nd++;
	}
	if(nd == 0)
		return 0;
	hasmax := 0;
	maxv: big = big 0;
	if(j < len pat && pat[j] == ','){
		j++;
		while(j < len pat && pat[j] >= '0' && pat[j] <= '9'){
			maxv = maxv * big 10 + big int (pat[j] - '0');
			j++;
			hasmax = 1;
		}
	}
	if(j < len pat && pat[j] == '}'){
		if(hasmax != 0 && maxv < minv)
			errthrow(E_SYNTAX,
				"numbers out of order in {} quantifier");
		return j + 1 - i;
	}
	return 0;
}

# early syntax validation: balanced groups/classes, legal quantifier use
rxchecksyntax(pat: string, flags: int)
{
	i := 0;
	prev := 0;	# 0 = nothing to repeat, 1 = atom, 2 = quantifier
	depth := 0;
	while(i < len pat){
		c := pat[i];
		if(c == '\\'){
			if(i + 1 >= len pat)
				errthrow(E_SYNTAX, "trailing backslash");
			e := int pat[i+1];
			if((e == 'p' || e == 'P' || e == 'u' ||
			    e == 'q') &&
			   i + 2 < len pat && pat[i+2] == '{'){
				j := i + 3;
				while(j < len pat && pat[j] != '}')
					j++;
				if(j < len pat)
					j++;
				i = j;
				prev = 1;
				continue;
			}
			i += 2;
			prev = 1;
			continue;
		}
		if(c == '['){
			j := i + 1;
			if(j < len pat && (pat[j] == '^'))
				j++;
			if(j < len pat && pat[j] == ']' &&
			   (flags & (16 | 128)) == 0){
				# an empty class is a valid never-matching class
				# in non-unicode mode
				i = j + 1;
				prev = 1;
				continue;
			}
			closed := 0;
			prevch := -1;
			cdepth := 0;
			while(j < len pat){
				if(pat[j] == '\\'){
					prevch = -1;
					j += 2;
					continue;
				}
				if(pat[j] == '[' && (flags & 128) != 0){
					cdepth++;
					prevch = -1;
					j++;
					continue;
				}
				if(pat[j] == ']'){
					if(cdepth > 0){
						cdepth--;
						prevch = -1;
						j++;
						continue;
					}
					closed = 1;
					j++;
					break;
				}
				if(pat[j] == '-' && prevch >= 0 &&
				   (flags & 128) == 0 &&
				   j + 1 < len pat && pat[j+1] != ']' &&
				   pat[j+1] != '\\'){
					if(int pat[j+1] < prevch)
						errthrow(E_SYNTAX,
						  "range out of order in character class");
					prevch = -1;
					j += 2;
					continue;
				}
				prevch = int pat[j];
				j++;
			}
			if(closed == 0)
				errthrow(E_SYNTAX, "unterminated character class");
			i = j;
			prev = 1;
			continue;
		}
		if(c == '('){
			depth++;
			i++;
			if(i < len pat && pat[i] == '?'){
				i++;
				if(i < len pat && (pat[i] == ':' ||
				   pat[i] == '=' || pat[i] == '!')){
					i++;
				}else if(i < len pat && pat[i] == '<'){
					i++;
					if(i < len pat && (pat[i] == '=' ||
					   pat[i] == '!')){
						i++;
					}else{
						while(i < len pat && pat[i] != '>')
							i++;
						if(i < len pat)
							i++;
					}
				}
			}
			prev = 0;
			continue;
		}
		if(c == ')'){
			if(depth == 0)
				errthrow(E_SYNTAX,
					"unmatched closing parenthesis");
			depth--;
			i++;
			prev = 1;
			continue;
		}
		if(c == '|'){
			i++;
			prev = 0;
			continue;
		}
		if(c == '^' || c == '$'){
			i++;
			prev = 1;
			continue;
		}
		if(c == '*' || c == '+' || c == '?'){
			if(prev != 1)
				errthrow(E_SYNTAX, "nothing to repeat");
			i++;
			if(i < len pat && pat[i] == '?')
				i++;
			prev = 2;
			continue;
		}
		if(c == '{'){
			q := rxqlen(pat, i);
			if(q == 0){
				if((flags & (16 | 128)) != 0)
					errthrow(E_SYNTAX,
					  "incomplete quantifier");
				i++;
				prev = 1;
				continue;
			}
			if(prev == 0){
				# a leading {...} is a literal in non-unicode mode
				if((flags & (16 | 128)) != 0)
					errthrow(E_SYNTAX,
					  "incomplete quantifier");
				i++;
				prev = 1;
				continue;
			}
			if(prev != 1)
				errthrow(E_SYNTAX, "nothing to repeat");
			i += q;
			if(i < len pat && pat[i] == '?')
				i++;
			prev = 2;
			continue;
		}
		i++;
		prev = 1;
	}
	if(depth != 0)
		errthrow(E_SYNTAX, "unterminated group");
}

rxparse(pat: string, flags: int): int
{
	rxchecksyntax(pat, flags);
	rxn = 0;
	rxng = 1;
	rxgsn = 0;
	rxnogroup = 0;
	rxnnames = 0;
	for(gi0 := 0; gi0 < 64; gi0++){
		rxsave[gi0] = -1;
		rxend[gi0] = -1;
		rxgnames[gi0] = "";
	}
	rxflags = flags;
	rxnparts = 0;
	rxpstart = nil;
	rxpend = nil;
	(vs, nv) := rxvariants(pat);
	for(vi := 0; vi < nv; vi++){
		start := rxn;
		rxparse_seq(vs[vi]);
		rxaddpart(start, rxn);
	}
	# a decimal escape beyond the group count is a legacy octal escape
	for(ai3a := 0; ai3a < rxn; ai3a++){
		if(rxkind[ai3a] == 11 && rxoff[ai3a] > 0 &&
		   rxoff[ai3a] >= rxng){
			rxkind[ai3a] = 0;
			rxch[ai3a] = rxoff[ai3a];
			rxoff[ai3a] = 0;
		}
	}
	nname3 := 0;
	for(gg3a := 1; gg3a < rxng && gg3a < 64; gg3a++)
		if(rxgnames[gg3a] != "")
			nname3 = 1;
	if(nname3 == 0){
		for(ai3b := 0; ai3b < rxn; ai3b++)
			if(rxkind[ai3b] == 11 && rxoff[ai3b] < 0){
				rxkind[ai3b] = 15;
				rxset[ai3b] = rxraw[ai3b];
			}
		return 1;
	}
	# named backreferences may only use names the pattern defines
	for(ai3 := 0; ai3 < rxn; ai3++){
		if(rxkind[ai3] != 11 || rxoff[ai3] >= 0)
			continue;
		nmm := rxset[ai3];
		fnd := 0;
		for(gg3 := 1; gg3 < rxng && gg3 < 64; gg3++)
			if(rxgnames[gg3] == nmm)
				fnd = 1;
		if(fnd == 0)
			errthrow(E_SYNTAX,
				"invalid named capture reference");
	}
	return 1;
}

rxgroup(pat: string, i: int): (string, int)
{
	depth := 0;
	inch := 0;
	j := i;
	while(j < len pat){
		c := int pat[j];
		if(c == '\\'){
			j += 2;
			continue;
		}
		if(inch){
			if(c == ']')
				inch = 0;
			j++;
			continue;
		}
		if(c == '['){
			inch = 1;
			j++;
			continue;
		}
		if(c == '(')
			depth++;
		else if(c == ')'){
			depth--;
			if(depth == 0)
				return (pat[i+1:j], j + 1);
		}
		j++;
	}
	return (pat[i+1:len pat], len pat);
}

rxhexv(c: int): int
{
	if(c >= '0' && c <= '9')
		return c - '0';
	if(c >= 'a' && c <= 'f')
		return c - 'a' + 10;
	if(c >= 'A' && c <= 'F')
		return c - 'A' + 10;
	return -1;
}

rxutf8(cp: int): string
{
	return sys->sprint("%c", cp);
}

# decode \uXXXX and \u{...} escapes inside a group name
rxnmdec(s: string): string
{

	out := "";
	i := 0;
	while(i < len s){
		c := int s[i];
		if(c != '\\' || i + 1 >= len s){
			out += s[i:i+1];
			i++;
			continue;
		}
		if(int s[i+1] != 'u'){
			out += s[i:i+1];
			i++;
			continue;
		}
		cp := -1;
		j := i + 2;
		if(j < len s && s[j] == '{'){
			j++;
			cp = 0;
			while(j < len s && s[j] != '}'){
				h := rxhexv(int s[j]);
				if(h < 0){
					cp = -1;
					break;
				}
				cp = cp * 16 + h;
				j++;
			}
			if(j < len s && s[j] == '}')
				j++;
			else
				cp = -1;
		}else if(j + 4 <= len s){
			cp = 0;
			for(k := 0; k < 4; k++){
				h := rxhexv(int s[j+k]);
				if(h < 0){
					cp = -1;
					break;
				}
				cp = cp * 16 + h;
			}
			j += 4;
		}
		if(cp >= 55296 && cp <= 56319 && j + 6 <= len s &&
		   s[j] == '\\' && s[j+1] == 'u'){
			lo := 0;
			ok := 1;
			for(k := 0; k < 4; k++){
				h := rxhexv(int s[j+2+k]);
				if(h < 0)
					ok = 0;
				else
					lo = lo * 16 + h;
			}
			if(ok != 0 && lo >= 56320 && lo <= 57343){
				cp = 65536 + ((cp - 55296) << 10) + (lo - 56320);
				j += 6;
			}
		}
		if(cp < 0 || cp > 1114111){
			out += s[i:i+1];
			i++;
			continue;
		}
		out += rxutf8(cp);
		i = j;
	}
	return out;
}

rxinbounds(off: int, cnt: int, cp: int): int
{
	lo := 0;
	hi := cnt - 1;
	while(lo <= hi){
		mid := (lo + hi) / 2;
		if(cp < rxbounds[off+mid*2])
			hi = mid - 1;
		else if(cp > rxbounds[off+mid*2+1])
			lo = mid + 1;
		else
			return 1;
	}
	return 0;
}

# one element of a string is one code point in this VM
rxunib(s: string, pos: int): (int, int)
{
	return (int s[pos], pos + 1);
}

# RegExpIdentifierName: ID_Start (or $ _) then ID_Continue / ZWNJ / ZWJ
rxnmok(s: string): int
{
	if(len s == 0)
		return 0;
	save := rxbn;
	(so, sn) := rxplookup("ID_Start");
	(co, cn) := rxplookup("ID_Continue");
	ok := 1;
	if(sn == 0 || cn == 0)
		ok = 1;
	else{
		i := 0;
		first := 1;
		while(i < len s){
			(cp, nx) := rxunib(s, i);
			if(cp < 0){
				ok = 0;
				break;
			}
			if(first != 0){
				if(cp != '$' && cp != '_' &&
				   rxinbounds(so, sn, cp) == 0){
					ok = 0;
					break;
				}
			}else if(cp != '$' && cp != '_' && cp != 8204 &&
			         cp != 8205 && rxinbounds(co, cn, cp) == 0){
				ok = 0;
				break;
			}
			first = 0;
			i = nx;
		}
	}
	rxbn = save;
	return ok;
}

rxcountgroups(body: string): int
{
	n := 0;
	i := 0;
	while(i < len body){
		c := int body[i];
		if(c == '\\'){
			i += 2;
			continue;
		}
		if(c == '['){
			i++;
			while(i < len body && int body[i] != ']'){
				if(int body[i] == '\\')
					i++;
				i++;
			}
			i++;
			continue;
		}
		if(c == '('){
			isg := 1;
			if(i + 2 < len body && body[i+1] == '?'){
				if(body[i+2] == ':' || body[i+2] == '=' ||
				   body[i+2] == '!')
					isg = 0;
				else if(body[i+2] == '<' &&
				         i + 3 < len body &&
				         (body[i+3] == '=' || body[i+3] == '!'))
					isg = 0;
			}
			if(isg != 0)
				n++;
			i++;
			continue;
		}
		i++;
	}
	return n;
}

# assign group ids and names for the capturing groups inside a group
# body that will be parsed at match time; returns the base id
rxprebody(body: string): int
{
	base := rxng;
	i := 0;
	while(i < len body){
		c := int body[i];
		if(c == '\\'){
			i += 2;
			continue;
		}
		if(c == '['){
			i++;
			while(i < len body && int body[i] != ']'){
				if(int body[i] == '\\')
					i++;
				i++;
			}
			i++;
			continue;
		}
		if(c == '('){
			nm := "";
			isg := 1;
			if(i + 2 < len body && body[i+1] == '?'){
				if(body[i+2] == ':' || body[i+2] == '=' ||
				   body[i+2] == '!')
					isg = 0;
				else if(body[i+2] == '<'){
					# (?<name>...) captures, (?<= / (?<! do not
					if(i + 3 < len body && (body[i+3] == '=' ||
					   body[i+3] == '!'))
						isg = 0;
					else{
						j := i + 3;
						while(j < len body && body[j] != '>'){
							nm += body[j:j+1];
							j++;
						}
					}
				}
			}
			if(isg != 0){
				dm := rxnmdec(nm);
				if(nm != "" && !rxnmok(dm))
					errthrow(E_SYNTAX,
						"invalid capture group name");
				if(rxng < 64)
					rxgnames[rxng] = dm;
				rxng++;
			}
			i++;
			continue;
		}
		i++;
	}
	return base;
}

rxparse_seq(pat: string): int
{
	rxflags = rxflags;
	i := 0;
	while(i < len pat){
		c := int pat[i];
		if(c == '\\' && i + 1 < len pat){
			if(pat[i+1] == 'k' && i + 2 < len pat &&
			   pat[i+2] == '<'){
				kj := i + 3;
				jnm := "";
				while(kj < len pat && pat[kj] != '>'){
					jnm += pat[kj:kj+1];
					kj++;
				}
				if(kj < len pat){
					# forward references are legal; names are validated
					# after the whole pattern is parsed
					rxadd(11, 0, 0, rxnmdec(jnm), 1, 1);
					rxoff[rxn-1] = -1;
					rxraw[rxn-1] = "k<" + jnm + ">";
					i = kj + 1;
					(mnk, mxk, nik, lzk) := rxquant2(pat, i);
					i = nik;
					rxmin[rxn-1] = mnk;
					rxmax[rxn-1] = mxk;
					rxlazy[rxn-1] = lzk;
					continue;
				}
			}
			if(pat[i+1] >= '1' && pat[i+1] <= '9' &&
			   (i + 2 >= len pat || pat[i+2] < '0' || pat[i+2] > '9')){
				dg := int pat[i+1] - '0';
				rxadd(11, 0, 0, "", 1, 1);
				rxoff[rxn-1] = dg;
				i += 2;
				(mnq, mxq, niq, lzq) := rxquant2(pat, i);
				i = niq;
				rxmin[rxn-1] = mnq;
				rxmax[rxn-1] = mxq;
				rxlazy[rxn-1] = lzq;
				continue;
			}
			i++;
			e := int pat[i];
			if((e == 'p' || e == 'P') &&
			   i + 1 < len pat && pat[i+1] == '{'){
				j := i + 2;
				nm := "";
				while(j < len pat && pat[j] != '}'){
					nm += pat[j:j+1];
					j++;
				}
				if(j < len pat)
					j++;
				(pof, pcn) := rxplookup(nm);
				rxadd(7, 0, (e == 'P'), "", 1, 1);
				rxoff[rxn-1] = pof;
				rxcnt[rxn-1] = pcn;
				i = j;
				(mn, mx, ni, lz) := rxquant2(pat, i);
				i = ni;
				rxmin[rxn-1] = mn;
				rxmax[rxn-1] = mx;
				rxlazy[rxn-1] = lz;
				continue;
			}
			if(e == 'd' || e == 'D' || e == 'w' || e == 'W' || e == 's' || e == 'S'){
				set := "";
				for(ci := 0; ci < 128; ci++)
					set += "0";
				if(e == 'd' || e == 'D')
					for(ci = '0'; ci <= '9'; ci++)
						set[ci] = '1';
				else if(e == 'w' || e == 'W'){
					for(ci = 'a'; ci <= 'z'; ci++) set[ci] = '1';
					for(ci = 'A'; ci <= 'Z'; ci++) set[ci] = '1';
					for(ci = '0'; ci <= '9'; ci++) set[ci] = '1';
					set['_'] = '1';
				}else{
					set[' '] = '1'; set['	'] = '1'; set['
'] = '1';
					set['
'] = '1'; set[''] = '1'; set[''] = '1';
				}
				neg := 0;
				if(e == 'D' || e == 'W' || e == 'S')
					neg = 1;
				i++;
				rxadd(2, 0, neg, set, 1, 1);
				(mn, mx, ni, lz) := rxquant2(pat, i);
				i = ni;
				rxmin[rxn-1] = mn;
				rxmax[rxn-1] = mx;
				rxlazy[rxn-1] = lz;
				continue;
			}
			if(e == 'b' || e == 'B'){
				rxadd(14, 0, (e == 'B'), "", 1, 1);
				i++;
				continue;
			}
			(ch, ci) := rxesc(pat, i);
			i = ci;
			rxadd(0, ch, 0, "", 1, 1);
			i = i;
			# quantifier after escape
			(mn, mx, ni, lz) := rxquant2(pat, i);
			i = ni;
			rxmin[rxn-1] = mn;
			rxmax[rxn-1] = mx;
			rxlazy[rxn-1] = lz;
			continue;
		}
		if(c == '['){
			(set, ni1) := rxclass(pat, i);
			i = ni1;
			kn := 2;
			if(rxcntv > 0)
				kn = 7;
			rxadd(kn, 0, rxcneg, set, 1, 1);
			if(kn == 7){
				rxoff[rxn-1] = rxcoff;
				rxcnt[rxn-1] = rxcntv;
			}
			(mn, mx, ni2, lz) := rxquant2(pat, i);
			i = ni2;
			rxmin[rxn-1] = mn;
			rxmax[rxn-1] = mx;
			rxlazy[rxn-1] = lz;
			continue;
		}
		if(c == '.'){
			i++;
			rxadd(1, 0, 0, "", 1, 1);
			(mn, mx, ni, lz) := rxquant2(pat, i);
			i = ni;
			rxmin[rxn-1] = mn;
			rxmax[rxn-1] = mx;
			rxlazy[rxn-1] = lz;
			continue;
		}
		if(c == '^'){
			i++;
			rxadd(3, 0, 0, "", 1, 1);
			continue;
		}
		if(c == '$'){
			i++;
			rxadd(4, 0, 0, "", 1, 1);
			continue;
		}
		if(c == '(' && i + 2 < len pat &&
		   pat[i+1] == '?' &&
		   (pat[i+2] == '=' || pat[i+2] == '!')){
			kind := 5;
			if(pat[i+2] == '!')
				kind = 6;
			(inner, ni) := rxgroup(pat, i + 2);
			bs5 := rxprebody(inner);
			rxadd(kind, 0, 0, inner, 1, 1);
			rxoff[rxn-1] = bs5;
			i = ni;
			continue;
		}
		if(c == '(' && i + 3 < len pat &&
		   pat[i+1] == '?' && pat[i+2] == '<' &&
		   (pat[i+3] == '=' || pat[i+3] == '!')){
			kind := 12;
			if(pat[i+3] == '!')
				kind = 13;
			(innerlr, nilr) := rxgroup(pat, i);
			bodylr := "";
			if(len innerlr >= 3)
				bodylr = innerlr[3:];
			bslr := rxprebody(bodylr);
			rxadd(kind, 0, 0, bodylr, 1, 1);
			rxoff[rxn-1] = bslr;
			i = nilr;
			continue;
		}
		if(c == '('){
			(inner, end) := rxgroup(pat, i);
			q := 0;
			if(end < len pat)
				q = int pat[end];
			body := inner;
			if(len body >= 2 && body[0:2] == "?:")
				body = body[2:];
			else if(len body >= 2 && body[0:1] == "?" &&
			        body[1:2] == "<"){
				k2 := 2;
				while(k2 < len body && body[k2] != '>')
					k2++;
				if(k2 < len body)
					body = body[k2+1:];
			}
			named := 0;
			if(len inner >= 3 && inner[0:2] == "?<" &&
			   inner[2:3] != "=" && inner[2:3] != "!")
				named = 1;
			# an ordinary capturing group keeps its parentheses in the
			# body so quantified/alternating bodies still take a slot
			if(len inner == 0 || inner[0:1] != "?" ||
			   named != 0)
				body = "(" + inner + ")";
			if(q == '*' || q == '+' || q == '?' || q == '{'){
				bs8 := rxprebody(body);
				rxadd(8, 0, 0, body, 1, 1);
				rxoff[rxn-1] = bs8;
				(mn2, mx2, ni2, lz) := rxquant2(pat, end);
				i = ni2;
				rxmin[rxn-1] = mn2;
				rxmax[rxn-1] = mx2;
				rxlazy[rxn-1] = lz;
				continue;
			}
			if(rxhasalt(body)){
				if(named != 0 ||
				   len inner == 0 || inner[0:1] != "?"){
					kna := 2;
					nma := "";
					alta := inner;
					if(named != 0){
						while(kna < len inner &&
						      inner[kna] != '>'){
							nma += inner[kna:kna+1];
							kna++;
						}
						alta = "";
						if(kna < len inner)
							alta = inner[kna+1:];
					}
					dma := rxnmdec(nma);
					if(named != 0 && !rxnmok(dma))
						errthrow(E_SYNTAX,
							"invalid capture group name");
					gida := rxng;
					rxng++;
					if(gida < 64 && named != 0)
						rxgnames[gida] = dma;
					bsa := rxprebody(alta);
					rxadd(9, 0, 0, "", 1, 1);
					rxoff[rxn-1] = gida;
					rxadd(8, 0, 0, alta, 1, 1);
					rxoff[rxn-1] = bsa;
					rxadd(10, 0, 0, "", 1, 1);
					rxoff[rxn-1] = gida;
					i = end;
					continue;
				}
				bs8b := rxprebody(body);
				rxadd(8, 0, 0, body, 1, 1);
				rxoff[rxn-1] = bs8b;
				i = end;
				continue;
			}
			if(len inner >= 2 && inner[0:2] == "?:"){
				i += 3;
				continue;
			}
			if(rxnogroup != 0){
				i++;
				continue;
			}
			gid9 := rxng;
			rxng++;
			rxadd(9, 0, 0, "", 1, 1);
			rxoff[rxn-1] = gid9;
			if(rxgsn < 64){
				rxgstack[rxgsn] = gid9;
				rxgsn++;
			}
			if(len inner >= 2 && inner[0:1] == "?" &&
			   inner[1:2] == "<"){
				k3 := 2;
				while(k3 < len inner && inner[k3] != '>')
					k3++;
				if(k3 < len inner){
					dm9 := rxnmdec(inner[2:k3]);
					if(!rxnmok(dm9))
						errthrow(E_SYNTAX,
							"invalid capture group name");
					if(gid9 < 64)
						rxgnames[gid9] = dm9;
					i += 1 + k3 + 1;
					continue;
				}
			}
			i++;
			continue;
		}
		if(c == ')'){
			if(rxgsn > 0){
				rxgsn--;
				rxadd(10, 0, 0, "", 1, 1);
				rxoff[rxn-1] = rxgstack[rxgsn];
			}
			i++;
			continue;
		}
		if(c == '|'){
			i++;
			continue;
		}
		i++;
		rxadd(0, c, 0, "", 1, 1);
		(mn, mx, ni, lz) := rxquant2(pat, i);
		i = ni;
		rxmin[rxn-1] = mn;
		rxmax[rxn-1] = mx;
	}
	return 1;
}

rxquant2(pat: string, i: int): (int, int, int, int)
{
	lz := 0;
	if(i >= len pat)
		return (1, 1, i, 0);
	c := int pat[i];
	if(c == '*'){
		i++;
		if(i < len pat && pat[i] == '?'){
			i++;
			lz = 1;
		}
		return (0, 1073741824, i, lz);
	}
	if(c == '+'){
		i++;
		if(i < len pat && pat[i] == '?'){
			i++;
			lz = 1;
		}
		return (1, 1073741824, i, lz);
	}
	if(c == '?'){
		i++;
		if(i < len pat && pat[i] == '?'){
			i++;
			lz = 1;
		}
		return (0, 1, i, lz);
	}
	if(c == '{'){
		j := i + 1;
		mn := 0;
		seen := 0;
		for(; j < len pat && pat[j] >= '0' && pat[j] <= '9'; j++){
			mn = mn * 10 + int pat[j] - '0';
			seen = 1;
		}
		mx := mn;
		if(j < len pat && pat[j] == ','){
			j++;
			mx = 1073741824;
			if(j < len pat && pat[j] >= '0' && pat[j] <= '9'){
				mx = 0;
				for(; j < len pat && pat[j] >= '0' && pat[j] <= '9'; j++)
					mx = mx * 10 + int pat[j] - '0';
			}
		}
		if(j < len pat && pat[j] == '}')
			j++;
		if(!seen)
			return (1, 1, i, 0);
		if(j < len pat && pat[j] == '?'){
			j++;
			lz = 1;
		}
		return (mn, mx, j, lz);
	}
	return (1, 1, i, 0);
}

rxwordc(c: int): int
{
	if(c >= 'a' && c <= 'z')
		return 1;
	if(c >= 'A' && c <= 'Z')
		return 1;
	if(c >= '0' && c <= '9')
		return 1;
	if(c == '_')
		return 1;
	return 0;
}

rxatom(text: string, pos: int, ai: int): int
{	rxadv = 1;
	k := rxkind[ai];
	if(k == 3)
		return pos == 0 || ((rxflags & 4) != 0 && pos > 0 && text[pos-1] == '\n');
	if(k == 4)
		return pos == len text || ((rxflags & 4) != 0 && pos < len text && text[pos] == '\n');
	if(k == 15){
		raw15 := rxset[ai];
		l15 := len raw15;
		if(pos + l15 > len text)
			return -1;
		if(text[pos:pos+l15] != raw15)
			return -1;
		return rxmatchat(text, pos + l15, ai + 1);
	}
	if(k == 14){
		rxadv = 0;
		bw := 0;
		aw := 0;
		if(pos > 0 && rxwordc(int text[pos-1]))
			bw = 1;
		if(pos < len text && rxwordc(int text[pos]))
			aw = 1;
		hit := 0;
		if(bw != aw)
			hit = 1;
		if(rxneg[ai] != 0)
			hit = !hit;
		return hit;
	}
	if(pos >= len text)
		return 0;
	c := int text[pos];
	if(k == 1){
		if((rxflags & 8) != 0)
			return 1;
		return c != '\n';
	}
	if(k == 0){
		if(rxch[ai] == -1)
			return 0;
		if((rxflags & 2) != 0)
			return rxislower(c) == rxislower(rxch[ai]);
		return c == rxch[ai];
	}
	if(k == 7){
		(cp, adv) := rxcp(text, pos);
		rxadv = adv;
		hit7 := 0;
		bs7 := rxset[ai];
		if(cp < 128 && cp < len bs7 && bs7[cp] == '1')
			hit7 = 1;
		if(hit7 == 0)
			hit7 = rxinrange(ai, cp);
		if(rxneg[ai])
			hit7 = !hit7;
		return hit7;
	}
	if(k == 2){
		lc := c;
		if((rxflags & 2) != 0)
			lc = rxislower(c);
		hit := 0;
		bs := rxset[ai];
		if(lc < 128 && lc < len bs && bs[lc] == '1')
			hit = 1;
		if((rxflags & 2) != 0){
			uc := c;
			if(c >= 'a' && c <= 'z')
				uc = c - 32;
			if(uc < 128 && uc < len bs && bs[uc] == '1')
				hit = 1;
		}
		if(rxneg[ai])
			hit = !hit;
		return hit;
	}
	return 0;
}

rxmatchat(text: string, pos: int, ai: int): int
{
	if(ai >= rxlimit)
		return pos;
	k := rxkind[ai];
	mn := rxmin[ai];
	mx := rxmax[ai];
	if(k == 11){
		gidb := rxoff[ai];
		if(gidb < 0)
			gidb = rxnamepick(rxset[ai]);
		sb := -1;
		eb := -1;
		if(gidb >= 0 && gidb < 64){
			sb = rxsave[gidb];
			eb = rxend[gidb];
		}
		lnb := 0;
		if(sb >= 0 && eb >= sb)
			lnb = eb - sb;
		if(pos + lnb > len text)
			return -1;
		if(lnb > 0 && text[pos:pos+lnb] != text[sb:eb])
			return -1;
		return rxmatchat(text, pos + lnb, ai + 1);
	}
	if(k == 9){
		gid9 := rxoff[ai];
		if(gid9 >= 0 && gid9 < 64){
			rxsave[gid9] = pos;
			rxend[gid9] = -1;
		}
		return rxmatchat(text, pos, ai + 1);
	}
	if(k == 10){
		gid9 := rxoff[ai];
		if(gid9 >= 0 && gid9 < 64)
			rxend[gid9] = pos;
		return rxmatchat(text, pos, ai + 1);
	}
	if(k == 3 || k == 4){
		if(!rxatom(text, pos, ai))
			return -1;
		return rxmatchat(text, pos, ai + 1);
	}
	if(k == 12 || k == 13){
		innerb := rxset[ai];
		saveNb := rxn;
		saveLb := rxlimit;
		saveGb := rxnogroup;
		saveGbng := rxng;
		bbs := rxoff[ai];
		if(bbs < 0)
			bbs = 0;
		okb := 0;
		stb := 0;
		enb := 0;
		sb := array[64] of int;
		eb := array[64] of int;
		rxnogroup = 0;
		rxng = bbs;
		stb = rxn;
		rxparse_seq(innerb);
		rxng = saveGbng;
		rxnogroup = saveGb;
		enb = rxn;
		rxlimit = enb;
		subb := text[0:pos];
		for(slb := 0; slb <= pos; slb++){
			for(zb := 0; zb < 64; zb++){
				sb[zb] = rxsave[zb];
				eb[zb] = rxend[zb];
			}
			rbl := rxmatchat(subb, slb, stb);
			if(rbl == pos){
				okb = 1;
				break;
			}
			for(zb = 0; zb < 64; zb++){
				rxsave[zb] = sb[zb];
				rxend[zb] = eb[zb];
			}
		}
		if(okb == 0)
			for(zb := 0; zb < 64; zb++){
				rxsave[zb] = sb[zb];
				rxend[zb] = eb[zb];
			}
		rxlimit = saveLb;
		rxn = saveNb;
		if(k == 13)
			okb = !okb;
		if(okb == 0)
			return -1;
		return rxmatchat(text, pos, ai + 1);
	}
	if(k == 5 || k == 6){
		inner7 := rxset[ai];
		saveN7 := rxn;
		saveL7 := rxlimit;
		saveG7 := rxnogroup;
		saveG7ng := rxng;
		b7 := rxoff[ai];
		if(b7 < 0)
			b7 = 0;
		rxnogroup = 0;
		rxng = b7;
		st7 := rxn;
		rxparse_seq(inner7);
		rxng = saveG7ng;
		rxnogroup = saveG7;
		en7 := rxn;
		rxlimit = en7;
		r7 := rxmatchat(text, pos, st7);
		rxlimit = saveL7;
		rxn = saveN7;
		ok7 := r7 >= 0;
		if(k == 6)
			ok7 = !ok7;
		if(!ok7)
			return -1;
		return rxmatchat(text, pos, ai + 1);
	}
	if(k == 8){
		body8 := rxset[ai];
		saveN8 := rxn;
		saveL8 := rxlimit;
		saveN8g := rxng;
		bs8m := rxoff[ai];
		if(bs8m < 0)
			bs8m = 0;
		alts8: array of string;
		abase8 := array[128] of int;
		nalt8 := 0;
		nogrp8 := 1;
		if(!rxhasalt(body8) && rxcountgroups(body8) == 0){
			alts8 = array[1] of string;
			alts8[0] = body8;
			nalt8 = 1;
			abase8[0] = bs8m;
		}else{
			(vs8x, nv8x) := rxvariants(body8);
			alts8 = vs8x;
			nalt8 = nv8x;
			vgoff := 0;
			for(vk := 0; vk < nalt8; vk++){
				abase8[vk] = bs8m + vgoff;
				vgoff += rxcountgroups(alts8[vk]);
			}
			nogrp8 = 0;
		}
		cap8 := len text - pos + 1;
		if(cap8 < 0)
			cap8 = 0;
		lim8 := mx;
		if(lim8 > cap8)
			lim8 = cap8;
		ps8 := array[cap8 + 2] of int;
		ngs8 := saveN8g - bs8m;
		if(ngs8 < 0)
			ngs8 = 0;
		if(ngs8 > 64)
			ngs8 = 64;
		snap8 := array[2 * (cap8 + 2) * (ngs8 + 1)] of int;
		cnt8 := 0;
		ps8[0] = pos;
		for(sz := 0; sz < ngs8; sz++){
			snap8[sz] = rxsave[bs8m+sz];
			snap8[(cap8 + 2) * (ngs8 + 1) + sz] = rxend[bs8m+sz];
		}
		cur8 := pos;
		while(cnt8 < lim8){
			adv8 := 0;
			empty8 := 0;
			for(ai8 := 0; ai8 < nalt8; ai8++){
				rxn = saveN8;
				saveG8 := rxnogroup;
				rxnogroup = nogrp8;
				rxng = abase8[ai8];
				rxparse_seq(alts8[ai8]);
				rxng = saveN8g;
				rxnogroup = saveG8;
				aen8 := rxn;
				rxlimit = aen8;
				e8 := rxmatchat(text, cur8, saveN8);
				if(e8 >= 0 &&
				   (e8 != cur8 || cnt8 < mn)){
					if(e8 == cur8)
						empty8 = 1;
					cur8 = e8;
					adv8 = 1;
					break;
				}
			}
			if(adv8 == 0)
				break;
			cnt8++;
			ps8[cnt8] = cur8;
			for(sz = 0; sz < ngs8; sz++){
				snap8[cnt8 * (ngs8 + 1) + sz] =
					rxsave[bs8m+sz];
				snap8[(cap8 + 2) * (ngs8 + 1) +
				      cnt8 * (ngs8 + 1) + sz] =
					rxend[bs8m+sz];
			}
			if(empty8 != 0){
				while(cnt8 < mn){
					cnt8++;
					ps8[cnt8] = cur8;
				}
				break;
			}
		}
		rxlimit = saveL8;
		rxn = saveN8;
		if(rxlazy[ai] != 0){
			for(k8 := mn; k8 <= cnt8; k8++){
				for(sz := 0; sz < ngs8; sz++){
					rxsave[bs8m+sz] =
						snap8[k8 * (ngs8 + 1) + sz];
					rxend[bs8m+sz] = snap8[
						(cap8 + 2) * (ngs8 + 1) +
						k8 * (ngs8 + 1) + sz];
				}
				r8 := rxmatchat(text, ps8[k8], ai + 1);
				if(r8 >= 0)
					return r8;
			}
			return -1;
		}
		r8 := -1;
		for(k8 := cnt8; k8 >= mn; k8--){
			for(sz := 0; sz < ngs8; sz++){
				rxsave[bs8m+sz] =
					snap8[k8 * (ngs8 + 1) + sz];
				rxend[bs8m+sz] = snap8[
					(cap8 + 2) * (ngs8 + 1) +
					k8 * (ngs8 + 1) + sz];
			}
			r8 = rxmatchat(text, ps8[k8], ai + 1);
			if(r8 >= 0)
				break;
		}
		return r8;
	}
	lim := mx;
	cap := len text - pos + 1;
	if(lim > cap)
		lim = cap;
	ps := array[cap + 1] of int;
	cnt := 0;
	ps[0] = pos;
	cur := pos;
	while(cnt < lim){
		if(!rxatom(text, cur, ai))
			break;
		cur += rxadv;
		cnt++;
		ps[cnt] = cur;
	}
	if(rxlazy[ai] != 0){
		for(k2 := mn; k2 <= cnt; k2++){
			r := rxmatchat(text, ps[k2], ai + 1);
			if(r >= 0)
				return r;
		}
		return -1;
	}
	for(k2 := cnt; k2 >= mn; k2--){
		r := rxmatchat(text, ps[k2], ai + 1);
		if(r >= 0)
			return r;
	}
	return -1;
}

mkregex(src: string, flags: string): JsRead->V
{
	bits := 0;
	seen := 0;
	for(i := 0; i < len flags; i++){
		c := flags[i];
		bit := 0;
		if(c == 'g') bit = 1;
		else if(c == 'i') bit = 2;
		else if(c == 'm') bit = 4;
		else if(c == 's') bit = 8;
		else if(c == 'u') bit = 16;
		else if(c == 'y') bit = 32;
		else if(c == 'd') bit = 64;
		else if(c == 'v') bit = 128;
		else
			errthrow(E_SYNTAX, "invalid regular expression flags");
		if((seen & bit) != 0)
			errthrow(E_SYNTAX,
				"duplicate regular expression flag");
		seen = seen | bit;
		bits = bits | bit;
	}
	if((bits & 16) != 0 && (bits & 128) != 0)
		errthrow(E_SYNTAX,
			"cannot use unicode and unicodeSets flags together");
	# the constructor validates the pattern eagerly
	rxparse(src, bits);
	o := ref JsRead->Obj;
	o.nkind = OK_REGEX;
	o.boxed = src;
	o.off = bits;
	o.proto = regexproto;
	o.nelem = 0;
	return mkobj(o);
}

rxfind(text: string, from: int): (int, int)
{
	pat := "";
	for(fg := 0; fg < 64; fg++){
		rxsave[fg] = -1;
		rxend[fg] = -1;
	}
	if(from < 0)
		from = 0;
	for(st := from; st <= len text; st++){
		e := -1;
		for(pi := 0; pi < rxnparts; pi++){
			rxlimit = rxpend[pi];
			e = rxmatchat(text, st, rxpstart[pi]);
			if(e >= 0)
				break;
		}
		if(e >= 0)
			return (st, e);
	}
	return (-1, -1);
}

rxisrx(v: JsRead->V): int
{
	return v.tag == JsRead->VOBJ && v.o.nkind == OK_REGEX;
}

# getcapture: captured text for group id, -1 if the group did not match
# pick the group id for a name: the participating one among duplicates
rxnamepick(nm: string): int
{
	first := -1;
	for(gg := 1; gg < rxng && gg < 64; gg++){
		if(rxgnames[gg] != nm)
			continue;
		if(first < 0)
			first = gg;
		if(rxsave[gg] >= 0 && rxend[gg] >= rxsave[gg])
			return gg;
	}
	return first;
}

rxsubst(rep: string, matched: string, pre: string, post: string): string
{
	out := "";
	i := 0;
	while(i < len rep){
		c := rep[i];
		if(c != '$'){
			out += rep[i:i+1];
			i++;
			continue;
		}
		if(i + 1 >= len rep){
			out += "$";
			i++;
			continue;
		}
		d := rep[i+1];
		if(d == '$'){
			out += "$";
			i += 2;
		}else if(d == '&'){
			out += matched;
			i += 2;
		}else if(d == '`'){
			out += pre;
			i += 2;
		}else if(d == 39){
			out += post;
			i += 2;
		}else if(d >= '1' && d <= '9'){
			g := int d - '0';
			j := i + 2;
			if(j < len rep && rep[j] >= '0' && rep[j] <= '9'){
				g2 := g * 10 + int rep[j] - '0';
				if(g2 < rxng){
					g = g2;
					j++;
				}
			}
			if(g < rxng && g < 64 && rxsave[g] >= 0 &&
			   rxend[g] >= rxsave[g])
				out += textcap[rxsave[g]:rxend[g]];
			i = j;
		}else if(d == '<'){
			hasn2 := 0;
			for(gg := 1; gg < rxng && gg < 64; gg++)
				if(rxgnames[gg] != "")
					hasn2 = 1;
			if(hasn2 == 0){
				# no groups object: "$<" is literal and scanning resumes
				# at the character after '<'
				out += "$<";
				i += 2;
			}else{
				j := i + 2;
				nm := "";
				while(j < len rep && rep[j] != '>'){
					nm += rep[j:j+1];
					j++;
				}
				if(j < len rep){
					gb := rxnamepick(nm);
					if(gb < 0)
						gb = rxnamepick(rxnmdec(nm));
					if(gb >= 0 && rxsave[gb] >= 0 &&
					   rxend[gb] >= rxsave[gb])
						out += textcap[rxsave[gb]:rxend[gb]];
					i = j + 1;
				}else{
					out += "$<";
					i += 2;
				}
			}
		}else{
			out += "$";
			i++;
		}
	}
	return out;
}

protochainget(q0: ref JsRead->Obj, name: string, recv: JsRead->V): JsRead->V
{
	q := q0;
	for(depth := 0; depth < 31 && q != nil; depth++){
		if(q.nkind != OK_PLAIN){
			pp2 := getprop(mkobj(q), name);
			if(pp2.tag != JsRead->VUNDEF)
				return pp2;
			q = q.proto;
			continue;
		}
		pp := getplain(q, name);
		if(pp.tag == JsRead->VOBJ && pp.o.nkind == OK_ACCESSOR){
			gv := pp.o.gfn;
			if(gv.tag == JsRead->VFUNC || gv.tag == VNATIVE)
				return callv(curg, currr, gv, recv, nil);
			return mkundef();
		}
		if(pp.tag != JsRead->VUNDEF)
			return pp;
		q = q.proto;
	}
	return mkundef();
}

isobjv(v: JsRead->V): int
{
	if(v.tag == JsRead->VFUNC || v.tag == VNATIVE)
		return 1;
	if(v.tag == JsRead->VOBJ && v.o.nkind != OK_SYMBOL)
		return 1;
	return 0;
}

rxfastok(rx: JsRead->V): int
{
	if(rx.tag != JsRead->VOBJ || rx.o.nkind != OK_REGEX)
		return 0;
	if(rx.o.proto != regexproto)
		return 0;
	if(hasplain(rx.o, "exec") || hasplain(rx.o, "flags") ||
	   hasplain(rx.o, "global") || hasplain(rx.o, "lastIndex") ||
	   hasplain(rx.o, "constructor") || hasplain(rx.o, "@@match") ||
	   hasplain(rx.o, "unicode") || hasplain(rx.o, "sticky"))
		return 0;
	cv := getprop(rx, "constructor");
	if(cv.tag != JsRead->VUNDEF){
		if(cv.tag != VNATIVE || cv.b != N_REGEX_CTOR)
			return 0;
		sp := getprop(cv, "@@species");
		if(sp.tag != JsRead->VUNDEF && sp.tag != JsRead->VNULL){
			if(sp.tag != VNATIVE || sp.b != N_REGEX_CTOR)
				return 0;
		}
	}
	return 1;
}

rxexec1(g: ref G, rr: ref JsRead->R, ex: JsRead->V, rx: JsRead->V,
	s: string): JsRead->V
{
	one := array[1] of JsRead->V;
	one[0] = mkstr(s);
	if(ex.tag == JsRead->VFUNC || ex.tag == VNATIVE ||
	   (ex.tag == JsRead->VOBJ &&
	    (ex.o.nkind == OK_BOUND || ex.o.nkind == OK_PROXY)))
		return callv(g, rr, ex, rx, one);
	return native(N_REGEX_EXEC, g, rr, rx, one);
}

# GetSubstitution over an explicit capture list and groups object
rxsubstv(rep: string, s: string, pos: int, matched: string,
	caps: array of JsRead->V, named: JsRead->V): string
{
	out := "";
	i := 0;
	while(i < len rep){
		c := rep[i];
		if(c != '$' || i + 1 >= len rep){
			out += rep[i:i+1];
			i++;
			continue;
		}
		d := rep[i+1];
		if(d == '$'){
			out += "$";
			i += 2;
			continue;
		}
		if(d == '&'){
			out += matched;
			i += 2;
			continue;
		}
		if(d == '`'){
			out += s[0:pos];
			i += 2;
			continue;
		}
		if(d == '\''){
			out += s[pos+len matched:];
			i += 2;
			continue;
		}
		if(d >= '0' && d <= '9'){
			dg := int d - '0';
			j := i + 2;
			if(j < len rep && rep[j] >= '0' && rep[j] <= '9'){
				dg2 := dg * 10 + int rep[j] - '0';
				if(dg2 >= 1 && dg2 <= len caps){
					dg = dg2;
					j++;
				}
			}
			if(dg >= 1 && dg <= len caps){
				cv5 := caps[dg-1];
				if(cv5.tag != JsRead->VUNDEF)
					out += strval(cv5);
				i = j;
				continue;
			}
			out += "$";
			i++;
			continue;
		}
		if(d == '<'){
			if(named.tag == JsRead->VUNDEF){
				out += "$<";
				i += 2;
				continue;
			}
			j := i + 2;
			nm := "";
			while(j < len rep && rep[j] != '>'){
				nm += rep[j:j+1];
				j++;
			}
			if(j < len rep){
				if(named.tag == JsRead->VNULL ||
				   (named.tag == JsRead->VOBJ &&
				    named.o.nkind == OK_SYMBOL))
					typethrow("Cannot convert to object");
				cv6 := getprop(named, nm);
				if(cv6.tag != JsRead->VUNDEF)
					out += strval(toprim(curg, currr, cv6,
						"string"));
				i = j + 1;
			}else{
				out += "$<";
				i += 2;
			}
			continue;
		}
		out += "$";
		i++;
	}
	return out;
}

# RegExp.prototype[@@replace] over RegExpExec results
rxreplaceg(g: ref G, rr: ref JsRead->R, rx: JsRead->V, sx: string,
	repl: JsRead->V): string
{
	functional := 0;
	if(repl.tag == JsRead->VFUNC || repl.tag == VNATIVE)
		functional = 1;
	if(repl.tag == JsRead->VOBJ &&
	   (repl.o.nkind == OK_BOUND || repl.o.nkind == OK_PROXY))
		functional = 1;
	reps := "";
	if(functional == 0)
		reps = strval(toprim(g, rr, repl, "string"));
	fl := strval(toprim(g, rr, getprop(rx, "flags"), "string"));
	glob := 0;
	funi := 0;
	for(fi := 0; fi < len fl; fi++){
		fc := int fl[fi];
		if(fc == 'g')
			glob = 1;
		else if(fc == 'u' || fc == 'v')
			funi = 1;
	}
	results := newlist();
	if(glob != 0)
		setprop(rx, "lastIndex", mkint(0));
	ex := getprop(rx, "exec");
	if(glob != 0){
		for(;;){
			res := rxexec1(g, rr, ex, rx, sx);
			if(res.tag == JsRead->VNULL)
				break;
			if(res.tag != JsRead->VOBJ && res.tag != JsRead->VFUNC &&
			   res.tag != VNATIVE)
				typethrow("exec result is not an object");
			listpush(results, res);
			ms := strval(toprim(g, rr, getprop(res, "0"),
				"string"));
			if(ms == ""){
				ipos := tointarg(getprop(rx, "lastIndex"), 0);
				if(ipos < 0)
					ipos = 0;
				if(ipos > len sx)
					ipos = len sx;
				npos := ipos + 1;
				if(funi != 0 && ipos + 1 < len sx){
					c0 := int sx[ipos];
					if(c0 >= 55296 && c0 <= 56319)
						npos = ipos + 2;
				}
				setprop(rx, "lastIndex", mkint(npos));
			}
		}
	}else{
		res1 := rxexec1(g, rr, ex, rx, sx);
		if(res1.tag != JsRead->VNULL){
			if(res1.tag != JsRead->VOBJ &&
			   res1.tag != JsRead->VFUNC && res1.tag != VNATIVE)
				typethrow("exec result is not an object");
			listpush(results, res1);
		}
	}
	out := "";
	nextp := 0;
	for(ri := 0; ri < results.nelem; ri++){
		res := results.elems[ri];
		rlen := tointarg(getprop(res, "length"), 0);
		matched := strval(toprim(g, rr, getprop(res, "0"),
			"string"));
		pos := tointarg(getprop(res, "index"), 0);
		if(pos < 0)
			pos = 0;
		if(pos > len sx)
			pos = len sx;
		if(pos < nextp)
			continue;
		if(pos > nextp){
			out += sx[nextp:pos];
			nextp = pos;
		}
		ncap := rlen - 1;
		if(ncap < 0)
			ncap = 0;
		caps := array[ncap] of JsRead->V;
		for(ni := 1; ni <= ncap; ni++){
			cv := getprop(res, sys->sprint("%d", ni));
			if(cv.tag == JsRead->VUNDEF)
				caps[ni-1] = mkundef();
			else
				caps[ni-1] = mkstr(strval(toprim(g, rr,
					cv, "string")));
		}
		named := getprop(res, "groups");
		if(functional == 0 && named.tag != JsRead->VUNDEF &&
		   (named.tag == JsRead->VNULL ||
		    (named.tag == JsRead->VOBJ &&
		     named.o.nkind == OK_SYMBOL)))
			typethrow("Cannot convert to object");
		replv := "";
		if(functional != 0){
			na := ncap + 3;
			if(named.tag != JsRead->VUNDEF)
				na++;
			args := array[na] of JsRead->V;
			k := 0;
			args[k++] = mkstr(matched);
			for(ni := 0; ni < ncap; ni++)
				args[k++] = caps[ni];
			args[k++] = mkint(pos);
			args[k++] = mkstr(sx);
			if(named.tag != JsRead->VUNDEF)
				args[k++] = named;
			replv = strval(toprim(g, rr,
				callv(g, rr, repl, mkundef(), args), "string"));
		}else
			replv = rxsubstv(reps, sx, pos, matched, caps, named);
		out += replv;
		if(matched != ""){
			nx := pos + len matched;
			if(nx > len sx)
				nx = len sx;
			if(nx > nextp)
				nextp = nx;
		}
	}
	if(nextp < 0)
		nextp = 0;
	if(nextp > len sx)
		nextp = len sx;
	out += sx[nextp:];
	return out;
}

rxapply(repl: JsRead->V, matched: string, off: int): string
{	textcap = rxinput;
	if(repl.tag == JsRead->VFUNC || repl.tag == VNATIVE){
		n := 3;
		for(gn1 := 1; gn1 < rxng && gn1 < 64; gn1++)
			n++;
		hasn := 0;
		for(gn2 := 1; gn2 < rxng && gn2 < 64; gn2++)
			if(rxgnames[gn2] != "")
				hasn = 1;
		if(hasn != 0)
			n++;
		args := array[n] of JsRead->V;
		args[0] = mkstr(matched);
		k := 1;
		for(gn3 := 1; gn3 < rxng && gn3 < 64; gn3++){
			if(rxsave[gn3] >= 0 && rxend[gn3] >= rxsave[gn3])
				args[k] = mkstr(textcap[rxsave[gn3]:rxend[gn3]]);
			else
				args[k] = mkundef();
			k++;
		}
		args[k] = mkint(off);
		k++;
		args[k] = mkstr(textcap);
		k++;
		gob := ref JsRead->Obj;
		gob.nkind = OK_PLAIN;
		gob.nullproto = 1;
		if(hasn != 0){

			for(gn4 := 1; gn4 < rxng && gn4 < 64; gn4++){
				if(rxgnames[gn4] == "")
					continue;
				if(rxsave[gn4] >= 0 && rxend[gn4] >= rxsave[gn4])
					setplain(gob, rxgnames[gn4],
						mkstr(textcap[rxsave[gn4]:rxend[gn4]]));
				else
					setplain(gob, rxgnames[gn4], mkundef());
			}
			args[k] = mkobj(gob);
		}
		return strval(callv(curg, currr, repl, mkundef(), args));
	}
	return rxsubst(strval(repl), matched,
		rxinput[0:off], rxinput[off+len matched:]);
}

rxreplace(text: string, rv: JsRead->V, repl: JsRead->V, forceglobal: int): string
{
	o := rv.o;
	rxinput = text;
	src := o.boxed;
	fl := o.off;
	rxparse(src, fl);
	global := forceglobal != 0 || (o.off & 1) != 0;
	# collect every match before running the replacer: a replacer that
	# recompiles this RegExp must not affect the matches already found
	nst := array[len text + 2] of int;
	nen := array[len text + 2] of int;
	nm := 0;
	cur := 0;
	for(;;){
		(st, en) := rxfind(text, cur);
		if(st < 0)
			break;
		if(nm < len nst){
			nst[nm] = st;
			nen[nm] = en;
			nm++;
		}
		if(en > st)
			cur = en;
		else{
			if(st < len text)
				cur = st + 1;
			else
				break;
		}
		if(!global)
			break;
		if(cur > len text)
			break;
	}
	out := "";
	cur = 0;
	for(mi := 0; mi < nm; mi++){
		st := nst[mi];
		en := nen[mi];
		rxinput = text;
		rxparse(src, fl);
		(cs, ce) := rxfind(text, st);
		out += text[cur:st];
		out += rxapply(repl, text[st:en], st);
		if(en > st)
			cur = en;
		else{
			if(st < len text)
				out += text[st:st+1];
			cur = st + 1;
		}
	}
	if(cur <= len text)
		out += text[cur:];
	return out;
}

rxsplit(text: string, rv: JsRead->V): ref JsRead->Obj
{
	o := rv.o;
	rxinput = text;
	rxparse(o.boxed, o.off);
	no := newlist();
	cur := 0;
	for(;;){
		(st, en) := rxfind(text, cur);
		if(st < 0)
			break;
		listpush(no, mkstr(text[cur:st]));
		for(gi := 1; gi < rxng && gi < 64; gi++){
			if(rxsave[gi] >= 0 && rxend[gi] >= rxsave[gi])
				listpush(no, mkstr(text[rxsave[gi]:rxend[gi]]));
			else
				listpush(no, mkundef());
		}
		if(en > st)
			cur = en;
		else{
			if(st < len text)
				cur = st + 1;
			else
				break;
		}
	}
	listpush(no, mkstr(text[cur:]));
	return no;
}

# RegExp.prototype[@@split] over RegExpExec results
rxsplitg(g: ref G, rr: ref JsRead->R, rx: JsRead->V, sx: string,
	lim: int): ref JsRead->Obj
{
	no := newlist();
	if(lim < 0)
		lim = 2147483647;
	if(lim == 0)
		return no;
	fl := "";
	fv := getprop(rx, "flags");
	if(fv.tag != JsRead->VUNDEF)
		fl = strval(toprim(g, rr, fv, "string"));
	uni := 0;
	hasy := 0;
	for(fi := 0; fi < len fl; fi++){
		fc := int fl[fi];
		if(fc == 'u' || fc == 'v')
			uni = 1;
		if(fc == 'y')
			hasy = 1;
	}
	nfl := fl;
	if(hasy == 0)
		nfl = fl + "y";
	ctor := getprop(rx, "constructor");
	if(ctor.tag == JsRead->VUNDEF)
		ctor = mknative(N_REGEX_CTOR);
	else if(isobjv(ctor) == 0)
		typethrow("constructor is not an object");
	sp := getprop(ctor, "@@species");
	if(sp.tag == JsRead->VUNDEF || sp.tag == JsRead->VNULL)
		sp = mknative(N_REGEX_CTOR);
	cargs := array[2] of JsRead->V;
	cargs[0] = rx;
	cargs[1] = mkstr(nfl);
	splitter := constructv(g, rr, sp, mkundef(), cargs);
	if(splitter.tag != JsRead->VOBJ && splitter.tag != JsRead->VFUNC &&
	   splitter.tag != VNATIVE)
		typethrow("splitter is not an object");
	if(len sx == 0){
		z0 := rxexec1(g, rr, getprop(splitter, "exec"), splitter,
			sx);
		if(z0.tag != JsRead->VNULL)
			return no;
		listpush(no, mkstr(""));
		return no;
	}
	p := 0;
	q := 0;
	while(q < len sx){
		setprop(splitter, "lastIndex", mkint(q));
		ex := getprop(splitter, "exec");
		z := rxexec1(g, rr, ex, splitter, sx);
		if(z.tag == JsRead->VNULL){
			if(uni != 0 && q + 1 < len sx){
				c0 := int sx[q];
				if(c0 >= 55296 && c0 <= 56319)
					q += 2;
				else
					q++;
			}else
				q++;
			continue;
		}
		if(z.tag != JsRead->VOBJ && z.tag != JsRead->VFUNC &&
		   z.tag != VNATIVE)
			typethrow("exec result is not an object");
		e := tointarg(getprop(splitter, "lastIndex"), 0);
		if(e > len sx)
			e = len sx;
		if(e == p){
			if(uni != 0 && q + 1 < len sx){
				c0 := int sx[q];
				if(c0 >= 55296 && c0 <= 56319)
					q += 2;
				else
					q++;
			}else
				q++;
			continue;
		}
		listpush(no, mkstr(sx[p:q]));
		if(no.nelem >= lim)
			return no;
		p = e;
		ncap := tointarg(getprop(z, "length"), 0) - 1;
		if(ncap < 0)
			ncap = 0;
		for(ci := 1; ci <= ncap; ci++){
			listpush(no, getprop(z, sys->sprint("%d", ci)));
			if(no.nelem >= lim)
				return no;
		}
		q = p;
	}
	listpush(no, mkstr(sx[p:]));
	return no;
}

rxisregexpv(v: JsRead->V): int
{
	if(v.tag != JsRead->VOBJ && v.tag != JsRead->VFUNC &&
	   v.tag != VNATIVE)
		return 0;
	m := getprop(v, "@@match");
	if(m.tag != JsRead->VUNDEF)
		return truthy(m);
	return v.tag == JsRead->VOBJ && v.o.nkind == OK_REGEX;
}

# RegExp.prototype[@@matchAll] over RegExpExec results
rxmatchallg(g: ref G, rr: ref JsRead->R, rx: JsRead->V, sx: string,
	needglobal: int): ref JsRead->Obj
{
	tmp := newlist();
	fl := "";
	fv := getprop(rx, "flags");
	if(fv.tag != JsRead->VUNDEF)
		fl = strval(toprim(g, rr, fv, "string"));
	ctor := getprop(rx, "constructor");
	if(ctor.tag == JsRead->VUNDEF)
		ctor = mknative(N_REGEX_CTOR);
	else if(isobjv(ctor) == 0)
		typethrow("constructor is not an object");
	sp := getprop(ctor, "@@species");
	if(sp.tag == JsRead->VUNDEF || sp.tag == JsRead->VNULL)
		sp = mknative(N_REGEX_CTOR);
	cargs := array[2] of JsRead->V;
	cargs[0] = rx;
	cargs[1] = mkstr(fl);
	matcher := constructv(g, rr, sp, mkundef(), cargs);
	if(matcher.tag != JsRead->VOBJ && matcher.tag != JsRead->VFUNC &&
	   matcher.tag != VNATIVE)
		typethrow("matcher is not an object");
	li := tointarg(getprop(rx, "lastIndex"), 0);
	if(li < 0)
		li = 0;
	setprop(matcher, "lastIndex", mkint(li));
	glob := 0;
	uni := 0;
	for(fi := 0; fi < len fl; fi++){
		fc := int fl[fi];
		if(fc == 'g')
			glob = 1;
		else if(fc == 'u' || fc == 'v')
			uni = 1;
	}
	if(glob == 0 && needglobal != 0)
		typethrow("matchAll requires a global regular expression");
	for(;;){
		z := rxexec1(g, rr, getprop(matcher, "exec"), matcher, sx);
		if(z.tag == JsRead->VNULL)
			break;
		if(z.tag != JsRead->VOBJ && z.tag != JsRead->VFUNC &&
		   z.tag != VNATIVE)
			typethrow("exec result is not an object");
		listpush(tmp, z);
		ms := strval(toprim(g, rr, getprop(z, "0"), "string"));
		if(ms == ""){
			ipos := tointarg(getprop(matcher, "lastIndex"), 0);
			if(ipos < 0)
				ipos = 0;
			npos := ipos + 1;
			if(uni != 0 && ipos + 1 < len sx){
				c0 := int sx[ipos];
				if(c0 >= 55296 && c0 <= 56319)
					npos = ipos + 2;
			}
			setprop(matcher, "lastIndex", mkint(npos));
		}
		if(glob == 0)
			break;
	}
	return tmp;
}

# ---------- Intl helpers ----------

intlthis(v: JsRead->V, cls: int): ref JsRead->Obj
{
	if(v.tag != JsRead->VOBJ || v.o.nkind != OK_PLAIN || v.o.cls != cls)
		typethrow("not an Intl object");
	return v.o;
}

# index into intlpro for an Intl constructor, -1 when not one
intlcidx(id: int): int
{
	case id {
	N_DTF_CTOR => return 0;
	N_NF_CTOR => return 1;
	N_COLL_CTOR => return 2;
	N_PLURAL_CTOR => return 3;
	N_LIST_CTOR => return 4;
	N_RTF_CTOR => return 5;
	N_SEG_CTOR => return 6;
	N_DISP_CTOR => return 7;
	N_DUR_CTOR => return 8;
	N_LOCALE_CTOR => return 9;
	}
	return -1;
}

intlproidx(cls: int): int
{
	return cls - IN_DTF;
}

intlopt(o: ref JsRead->Obj, name: string): JsRead->V
{
	if(o.pval.tag != JsRead->VOBJ)
		return mkundef();
	return getprop(o.pval, name);
}

intlstr(o: ref JsRead->Obj, name: string, def: string): string
{
	x := intlopt(o, name);
	if(x.tag == JsRead->VSTR)
		return x.s;
	return def;
}

intlnumopt(o: ref JsRead->Obj, name: string, def: int): int
{
	x := intlopt(o, name);
	if(x.tag == JsRead->VINT)
		return x.b;
	return def;
}

intlboolopt(o: ref JsRead->Obj, name: string, def: int): int
{
	x := intlopt(o, name);
	if(x.tag == JsRead->VBOOL)
		return x.b;
	if(x.tag == JsRead->VINT)
		return x.b != 0;
	return def;
}

# Basic BCP-47 canonicalization: language lower, script title, region upper.
intlcanon(tag: string): (string, int)
{
	if(tag == "")
		return ("", 0);
	parts: list of string;
	n := 0;
	start := 0;
	for(i := 0; i <= len tag; i++){
		if(i == len tag || tag[i] == '-' || tag[i] == '_'){
			if(i == start)
				return ("", 0);
			parts = tag[start:i] :: parts;
			n++;
			start = i + 1;
		}
	}
	arr := array[n] of string;
	for(i = n - 1; i >= 0; i--){
		arr[i] = hd parts;
		parts = tl parts;
	}
	out := "";
	inext := 0;
	for(i = 0; i < n; i++){
		p := arr[i];
		if(inext || p == "x"){
			inext = 1;
			p = strlower(p);
			if(i > 0)
				out += "-";
			out += p;
			continue;
		}
		if(i == 0){
			if(len p < 2 || len p > 8)
				return ("", 0);
			for(j := 0; j < len p; j++)
				if(!((p[j] >= 'a' && p[j] <= 'z') || (p[j] >= 'A' && p[j] <= 'Z')))
					return ("", 0);
			p = sys->sprint("%s", strlower(p));
		}else if(len p == 4){
			first := 1;
			for(j := 0; j < len p; j++)
				if(!((p[j] >= 'a' && p[j] <= 'z') || (p[j] >= 'A' && p[j] <= 'Z')))
					first = 0;
			if(first)
				p = strupper(p[0:1]) + strlower(p[1:]);
			else
				p = strlower(p);
		}else if(len p == 2 || (len p == 3 && p[0] >= '0' && p[0] <= '9')){
			p = strupper(p);
		}else
			p = strlower(p);
		if(p == "u")
			inext = 1;
		if(i > 0)
			out += "-";
		out += p;
	}
	return (out, 1);
}

strlower(s: string): string
{
	out := "";
	for(i := 0; i < len s; i++){
		c := int s[i];
		if(c >= 'A' && c <= 'Z')
			c = c + 32;
		out += sys->sprint("%c", c);
	}
	return out;
}

strupper(s: string): string
{
	out := "";
	for(i := 0; i < len s; i++){
		c := int s[i];
		if(c >= 'a' && c <= 'z')
			c = c - 32;
		out += sys->sprint("%c", c);
	}
	return out;
}

intlcanonlist(v: JsRead->V): ref JsRead->Obj
{
	out := newlist();
	if(v.tag == JsRead->VUNDEF)
		return out;
	if(v.tag == JsRead->VSTR){
		(t, ok) := intlcanon(v.s);
		if(!ok)
			errthrow(E_RANGE, "invalid language tag");
		listpush(out, mkstr(t));
		return out;
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_LIST){
		for(i := 0; i < v.o.nelem; i++){
			e := v.o.elems[i];
			if(e.tag != JsRead->VSTR)
				typethrow("language tag must be a string");
			(t, ok) := intlcanon(e.s);
			if(!ok)
				errthrow(E_RANGE, "invalid language tag");
			dup := 0;
			for(j := 0; j < out.nelem; j++)
				if(strval(out.elems[j]) == t)
					dup = 1;
			if(!dup)
				listpush(out, mkstr(t));
		}
		return out;
	}
	typethrow("locales must be a string or array");
	return out;
}

intlnew(cls: int, argv: array of JsRead->V): JsRead->V
{
	loc := "en-US";
	lv := argat(argv, 0);
	if(lv.tag != JsRead->VUNDEF){
		ls := intlcanonlist(lv);
		if(ls.nelem > 0)
			loc = strval(ls.elems[0]);
	}
	opts: JsRead->V;
	opts = mkundef();
	if(argv != nil && len argv >= 2)
		opts = argv[1];
	o := ref JsRead->Obj;
	o.nkind = OK_PLAIN;
	o.cls = cls;
	o.tstr = loc;
	if(opts.tag == JsRead->VOBJ)
		o.pval = opts;
	o.proto = intlpro[intlproidx(cls)];
	return mkobj(o);
}

intlgrouped(digits: string): string
{
	if(len digits <= 3)
		return digits;
	out := "";
	n := 0;
	for(i := len digits - 1; i >= 0; i--){
		out = digits[i:i+1] + out;
		n++;
		if(n == 3 && i > 0){
			out = "," + out;
			n = 0;
		}
	}
	return out;
}

intlnumstr(x: real, minf: int, maxf: int, grouping: int, sign: string): string
{
	neg := 0;
	y := x;
	if(isnanx(y)){
		if(sign == "always")
			return "+NaN";
		return "NaN";
	}
	if(y < 0.0){
		neg = 1;
		y = -y;
	}
	if(isinfx(y)){
		sg := "∞";
		if(neg) sg = "-∞";
		return sg;
	}
	if(maxf < 0) maxf = 0;
	if(minf > maxf) minf = maxf;
	if(maxf > 20) maxf = 20;
	scale := 1.0;
	for(i := 0; i < maxf; i++)
		scale = scale * 10.0;
	n := truncr(y * scale + 0.5);
	ip := n / int scale;
	fr := n % int scale;
	whole := tdpad(ip, 1);
	if(grouping)
		whole = intlgrouped(whole);
	frac := tdpad(fr, maxf);
	while(len frac > minf && len frac > 0 && frac[len frac-1] == '0')
		frac = frac[0:len frac-1];
	out := whole;
	if(len frac > 0)
		out += "." + frac;
	if(neg && n != 0)
		out = "-" + out;
	else if(sign == "always")
		out = "+" + out;
	return out;
}

intlpad2(n: int): string
{
	return tdpad(n, 2);
}

intlmonthname(mo: int, style: string): string
{
	names := array[12] of {"January", "February", "March", "April", "May",
		"June", "July", "August", "September", "October", "November",
		"December"};
	short := array[12] of {"Jan", "Feb", "Mar", "Apr", "May", "Jun",
		"Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
	if(style == "short")
		return short[mo-1];
	return names[mo-1];
}

intlweekday(wd: int, style: string): string
{
	names := array[7] of {"Sunday", "Monday", "Tuesday", "Wednesday",
		"Thursday", "Friday", "Saturday"};
	short := array[7] of {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
	if(style == "short")
		return short[wd];
	return names[wd];
}

# milliseconds -> date parts used by DateTimeFormat (UTC)
intldateparts(ms: real): (int, int, int, int, int, int, int, int)
{
	return dateparts(ms);
}

intlformatdate(o: ref JsRead->Obj, dv: JsRead->V): string
{
	ms := 0.0;
	if(dv.tag == JsRead->VUNDEF)
		ms = nowms();
	else if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_DATE)
		ms = dv.o.dval;
	else if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_PLAIN &&
	   dv.o.cls >= TD_PDATE && dv.o.cls <= TD_ZDT &&
	   dv.o.cls != TD_DURATION){
		dd := dv.o;
		if(dd.cls == TD_INSTANT || dd.cls == TD_ZDT)
			ms = real (dd.tsec * big 1000 +
				big (dd.tnsec / 1000000));
		else if(dd.cls == TD_PTIME)
			ms = (real (dd.th * 3600 + dd.tmi * 60 + dd.ts) *
				1000.0 + real dd.tms);
		else if(dd.cls == TD_PMD)
			ms = real (daysfrom(1972, dd.tm, dd.td) * 86400) *
				1000.0;
		else if(dd.cls == TD_PYM)
			ms = real (daysfrom(dd.ty, dd.tm, 1) * 86400) *
				1000.0;
		else
			ms = real (daysfrom(dd.ty, dd.tm, dd.td) * 86400 +
				dd.th * 3600 + dd.tmi * 60 + dd.ts) * 1000.0 +
				real dd.tms;
	}
	else if(dv.tag == JsRead->VSTR)
		ms = parseiso(dv.s);
	else
		ms = numval(toprim(curg, currr, dv, "number"));
	if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_PLAIN &&
	   (dv.o.cls == TD_INSTANT || dv.o.cls == TD_ZDT)){
		zone := intlstr(o, "timeZone", "");
		if(zone == "" && dv.o.cls == TD_ZDT)
			zone = dv.o.tstr;
		if(zone == "")
			zone = "UTC";
		off := tzoffsetat(zone, big tdrfloor(ms / 1000.0));
		ms = ms + real off * 1000.0;
	}
	(y, mo, d, h, mi, se, mm, wd) := intldateparts(ms);
	# styles
	ds := intlstr(o, "dateStyle", "");
	ts := intlstr(o, "timeStyle", "");
	if(ds != ""){
		dpart := "";
		if(ds == "full")
			dpart = intlweekday(wd, "long") + ", " +
				intlmonthname(mo, "long") + " " +
				sys->sprint("%d", d) + ", " +
				sys->sprint("%d", y);
		else if(ds == "long")
			dpart = intlmonthname(mo, "long") + " " +
				sys->sprint("%d", d) + ", " +
				sys->sprint("%d", y);
		else if(ds == "medium")
			dpart = intlmonthname(mo, "short") + " " +
				sys->sprint("%d", d) + ", " +
				sys->sprint("%d", y);
		else
			dpart = intlpad2(mo) + "/" + intlpad2(d) + "/" +
				tdpad(y % 100, 2);
		if(ts != ""){
			h12s := h % 12;
			if(h12s == 0) h12s = 12;
			tpart := sys->sprint("%d", h12s) + ":" +
				intlpad2(mi);
			if(ts != "short")
				tpart += ":" + intlpad2(se);
			if(h >= 12)
				tpart += " PM";
			else
				tpart += " AM";
			dpart += ", " + tpart;
		}
		return dpart;
	}
	ys := intlstr(o, "year", "");
	mos := intlstr(o, "month", "");
	das := intlstr(o, "day", "");
	hasDate := ys != "" || mos != "" || das != "";
	hs := intlstr(o, "hour", "");
	mis := intlstr(o, "minute", "");
	ses := intlstr(o, "second", "");
	hasTime := hs != "" || mis != "" || ses != "";
	if(!hasDate && !hasTime && ds == "" && ts == ""){
		tc := -1;
		if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_PLAIN)
			tc = dv.o.cls;
		if(tc == TD_PTIME){
			hs = "numeric";
			mis = "numeric";
			ses = "numeric";
		}else if(tc == TD_PYM){
			ys = "numeric";
			mos = "numeric";
		}else if(tc == TD_PMD){
			mos = "numeric";
			das = "numeric";
		}else{
			ys = "numeric";
			mos = "numeric";
			das = "numeric";
			if(tc == TD_DATETIME || tc == TD_INSTANT ||
			   tc == TD_ZDT){
				hs = "numeric";
				mis = "numeric";
				ses = "numeric";
			}
		}
		hasDate = ys != "" || mos != "" || das != "";
		hasTime = hs != "" || mis != "" || ses != "";
	}
	out := "";
	if(hasDate){
		if(mos == "long" || mos == "short" || mos == "narrow"){
			out = intlmonthname(mo, mos) + " " +
				sys->sprint("%d", d);
			if(ys != "")
				out += ", " + sys->sprint("%d", y);
		}else{
			mp := intlpad2(mo);
			if(mos == "2-digit")
				mp = intlpad2(mo);
			else
				mp = sys->sprint("%d", mo);
			dp := sys->sprint("%d", d);
			if(das == "2-digit")
				dp = intlpad2(d);
			yp := sys->sprint("%d", y);
			out = mp;
			if(das != "")
				out += "/" + dp;
			if(ys != "")
				out += "/" + yp;
		}
	}
	if(hasTime){
		h12 := h;
		pm := "AM";
		if(h >= 12) pm = "PM";
		h12 = h % 12;
		if(h12 == 0) h12 = 12;
		t := "";
		if(hs == "2-digit")
			t = intlpad2(h12);
		else
			t = sys->sprint("%d", h12);
		if(mis != "")
			t += ":" + intlpad2(mi);
		if(ses != "")
			t += ":" + intlpad2(se);
		t += " " + pm;
		if(out != "")
			out += ", ";
		out += t;
	}
	return out;
}

intlpartsdate(o: ref JsRead->Obj, dv: JsRead->V): JsRead->V
{
	ms := 0.0;
	if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_DATE)
		ms = dv.o.dval;
	else if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_PLAIN &&
	   dv.o.cls >= TD_PDATE && dv.o.cls <= TD_ZDT &&
	   dv.o.cls != TD_DURATION){
		dd := dv.o;
		if(dd.cls == TD_INSTANT || dd.cls == TD_ZDT)
			ms = real (dd.tsec * big 1000 +
				big (dd.tnsec / 1000000));
		else if(dd.cls == TD_PTIME)
			ms = real (dd.th * 3600 + dd.tmi * 60 + dd.ts) *
				1000.0 + real dd.tms;
		else if(dd.cls == TD_PMD)
			ms = real (daysfrom(1972, dd.tm, dd.td) * 86400) *
				1000.0;
		else if(dd.cls == TD_PYM)
			ms = real (daysfrom(dd.ty, dd.tm, 1) * 86400) *
				1000.0;
		else
			ms = real (daysfrom(dd.ty, dd.tm, dd.td) * 86400 +
				dd.th * 3600 + dd.tmi * 60 + dd.ts) * 1000.0 +
				real dd.tms;
	}
	if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_PLAIN &&
	   (dv.o.cls == TD_INSTANT || dv.o.cls == TD_ZDT)){
		zone := intlstr(o, "timeZone", "");
		if(zone == "" && dv.o.cls == TD_ZDT)
			zone = dv.o.tstr;
		if(zone == "")
			zone = "UTC";
		ms = ms + real tzoffsetat(zone,
			big tdrfloor(ms / 1000.0)) * 1000.0;
	}
	(y, mo, d, h, mi, se, mm, wd) := intldateparts(ms);
	no := newlist();
	ds := intlstr(o, "dateStyle", "");
	ts := intlstr(o, "timeStyle", "");
	if(ds != ""){
		if(ds == "full")
			intlpushpart(no, "weekday",
				intlweekday(wd, "long"));
		if(ds == "full" || ds == "long")
			intlpushpart(no, "month",
				intlmonthname(mo, "long"));
		else if(ds == "medium")
			intlpushpart(no, "month",
				intlmonthname(mo, "short"));
		else
			intlpushpart(no, "month", sys->sprint("%d", mo));
		if(ds == "full" || ds == "long" ||
		   ds == "medium"){
			if(ds == "full")
				intlpushpart(no, "literal", ", ");
			else
				intlpushpart(no, "literal", " ");
			intlpushpart(no, "day", sys->sprint("%d", d));
			intlpushpart(no, "literal", ", ");
			intlpushpart(no, "year", sys->sprint("%d", y));
		}else{
			intlpushpart(no, "literal", "/");
			intlpushpart(no, "day", sys->sprint("%d", d));
			intlpushpart(no, "literal", "/");
			intlpushpart(no, "year",
				tdpad(y % 100, 2));
		}
		if(ts != ""){
			intlpushpart(no, "literal", ", ");
			h12 := h % 12;
			if(h12 == 0) h12 = 12;
			intlpushpart(no, "hour",
				sys->sprint("%d", h12));
			intlpushpart(no, "literal", ":");
			intlpushpart(no, "minute", intlpad2(mi));
			if(ts != "short"){
				intlpushpart(no, "literal", ":");
				intlpushpart(no, "second", intlpad2(se));
			}
			intlpushpart(no, "literal", " ");
			dp := "AM";
			if(h >= 12)
				dp = "PM";
			intlpushpart(no, "dayPeriod", dp);
		}
		return mkobj(no);
	}
	ys := intlstr(o, "year", "");
	mos := intlstr(o, "month", "");
	das := intlstr(o, "day", "");
	hs := intlstr(o, "hour", "");
	mis := intlstr(o, "minute", "");
	ses := intlstr(o, "second", "");
	if(ys == "" && mos == "" && das == "" && hs == "" &&
	   mis == "" && ses == ""){
		tc := -1;
		if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_PLAIN)
			tc = dv.o.cls;
		if(tc == TD_PTIME){
			hs = "numeric"; mis = "numeric"; ses = "numeric";
		}else if(tc == TD_PYM){
			ys = "numeric"; mos = "numeric";
		}else if(tc == TD_PMD){
			mos = "numeric"; das = "numeric";
		}else{
			ys = "numeric"; mos = "numeric"; das = "numeric";
			if(tc == TD_DATETIME || tc == TD_INSTANT ||
			   tc == TD_ZDT){
				hs = "numeric"; mis = "numeric";
				ses = "numeric";
			}
		}
	}
	hasdate := ys != "" || mos != "" || das != "";
	hastime := hs != "" || mis != "" || ses != "";
	if(mos != ""){
		if(mos == "long" || mos == "short" || mos == "narrow")
			intlpushpart(no, "month", intlmonthname(mo, mos));
		else
			intlpushpart(no, "month", sys->sprint("%d", mo));
		if(das != "")
			intlpushpart(no, "literal", "/");
	}
	if(das != ""){
		if(das == "2-digit")
			intlpushpart(no, "day", intlpad2(d));
		else
			intlpushpart(no, "day", sys->sprint("%d", d));
		if(ys != "")
			intlpushpart(no, "literal", "/");
	}
	if(ys != ""){
		if(ys == "2-digit")
			intlpushpart(no, "year", intlpad2(y % 100));
		else
			intlpushpart(no, "year", sys->sprint("%d", y));
	}
	if(hastime){
		if(hasdate)
			intlpushpart(no, "literal", ", ");
		h12 := h % 12;
		if(h12 == 0) h12 = 12;
		if(hs == "2-digit")
			intlpushpart(no, "hour", intlpad2(h12));
		else
			intlpushpart(no, "hour", sys->sprint("%d", h12));
		if(mis != ""){
			intlpushpart(no, "literal", ":");
			intlpushpart(no, "minute", intlpad2(mi));
		}
		if(ses != ""){
			intlpushpart(no, "literal", ":");
			intlpushpart(no, "second", intlpad2(se));
		}
		intlpushpart(no, "literal", " ");
		dp2 := "AM";
		if(h >= 12)
			dp2 = "PM";
		intlpushpart(no, "dayPeriod", dp2);
	}
	return mkobj(no);
}

# parts array builder
intlpushpart(o: ref JsRead->Obj, typ: string, val: string)
{
	p := ref JsRead->Obj;
	p.nkind = OK_PLAIN;
	setplain(p, "type", mkstr(typ));
	setplain(p, "value", mkstr(val));
	listpush(o, mkobj(p));
}

intlresolved(o: ref JsRead->Obj): JsRead->V
{
	r := ref JsRead->Obj;
	r.nkind = OK_PLAIN;
	setplain(r, "locale", mkstr(o.tstr));
	if(o.cls == IN_DTF){
		setplain(r, "calendar", mkstr("gregory"));
		setplain(r, "numberingSystem", mkstr("latn"));
		setplain(r, "timeZone", mkstr(intlstr(o, "timeZone", "UTC")));
		ps := array[6] of {"year", "month", "day", "hour", "minute", "second"};
		for(i := 0; i < 6; i++){
			v := intlopt(o, ps[i]);
			if(v.tag == JsRead->VUNDEF && i > 2)
				continue;
			if(v.tag == JsRead->VUNDEF)
				v = mkstr("numeric");
			setplain(r, ps[i], v);
		}
		ds := intlopt(o, "dateStyle");
		if(ds.tag != JsRead->VUNDEF) setplain(r, "dateStyle", ds);
		ts := intlopt(o, "timeStyle");
		if(ts.tag != JsRead->VUNDEF) setplain(r, "timeStyle", ts);
		setplain(r, "hourCycle", mkstr(intlstr(o, "hourCycle", "h12")));
		setplain(r, "hour12", mkbool(1));
	}else if(o.cls == IN_NF){
		style := intlstr(o, "style", "decimal");
		setplain(r, "numberingSystem", mkstr("latn"));
		setplain(r, "style", mkstr(style));
		if(style == "currency"){
			setplain(r, "currency", mkstr(intlstr(o, "currency", "USD")));
			setplain(r, "currencyDisplay", mkstr(intlstr(o, "currencyDisplay", "symbol")));
			setplain(r, "currencySign", mkstr(intlstr(o, "currencySign", "standard")));
		}
		setplain(r, "minimumIntegerDigits", mkint(1));
		setplain(r, "minimumFractionDigits", mkint(intlnumopt(o, "minimumFractionDigits", 0)));
		setplain(r, "maximumFractionDigits", mkint(intlnumopt(o, "maximumFractionDigits", 3)));
		setplain(r, "useGrouping", mkbool(intlboolopt(o, "useGrouping", 1)));
		setplain(r, "notation", mkstr(intlstr(o, "notation", "standard")));
		setplain(r, "signDisplay", mkstr(intlstr(o, "signDisplay", "auto")));
		setplain(r, "roundingMode", mkstr("halfExpand"));
		setplain(r, "roundingIncrement", mkint(1));
		setplain(r, "roundingPriority", mkstr("auto"));
		setplain(r, "trailingZeroDisplay", mkstr("auto"));
		setplain(r, "compactDisplay", mkstr("short"));
	}else if(o.cls == IN_COLL){
		setplain(r, "usage", mkstr(intlstr(o, "usage", "sort")));
		setplain(r, "sensitivity", mkstr(intlstr(o, "sensitivity", "variant")));
		setplain(r, "ignorePunctuation", mkbool(0));
		setplain(r, "collation", mkstr("default"));
		setplain(r, "numeric", mkbool(0));
		setplain(r, "caseFirst", mkstr("false"));
	}else if(o.cls == IN_PLURAL){
		setplain(r, "type", mkstr(intlstr(o, "type", "cardinal")));
		setplain(r, "minimumIntegerDigits", mkint(1));
		setplain(r, "minimumFractionDigits", mkint(0));
		setplain(r, "maximumFractionDigits", mkint(3));
		cat := newlist();
		listpush(cat, mkstr("one"));
		listpush(cat, mkstr("other"));
		setplain(r, "pluralCategories", mkobj(cat));
	}else if(o.cls == IN_LIST){
		setplain(r, "type", mkstr(intlstr(o, "type", "conjunction")));
		setplain(r, "style", mkstr(intlstr(o, "style", "long")));
	}else if(o.cls == IN_RTF){
		setplain(r, "style", mkstr(intlstr(o, "style", "long")));
		setplain(r, "numeric", mkstr(intlstr(o, "numeric", "always")));
		setplain(r, "numberingSystem", mkstr("latn"));
	}else if(o.cls == IN_SEG){
		setplain(r, "granularity", mkstr(intlstr(o, "granularity", "grapheme")));
	}else if(o.cls == IN_DISP){
		setplain(r, "style", mkstr(intlstr(o, "style", "long")));
		setplain(r, "type", mkstr(intlstr(o, "type", "language")));
		setplain(r, "fallback", mkstr(intlstr(o, "fallback", "code")));
	}else if(o.cls == IN_DUR){
		setplain(r, "style", mkstr(intlstr(o, "style", "short")));
		setplain(r, "numberingSystem", mkstr("latn"));
	}
	return mkobj(r);
}

intlpartsnum(o: ref JsRead->Obj, xv: JsRead->V): JsRead->V
{
	x := numval(toprim(curg, currr, xv, "number"));
	style := intlstr(o, "style", "decimal");
	minf := intlnumopt(o, "minimumFractionDigits", 0);
	maxf := intlnumopt(o, "maximumFractionDigits", 3);
	suf := "";
	pre := "";
	if(style == "percent"){
		x = x * 100.0;
		suf = "%";
	}else if(style == "currency"){
		if(minf == 0) minf = 2;
		if(maxf == 3 && intlopt(o, "maximumFractionDigits").tag == JsRead->VUNDEF)
			maxf = 2;
		cur := intlstr(o, "currency", "USD");
		disp := intlstr(o, "currencyDisplay", "symbol");
		if(disp == "code")
			suf = " " + cur;
		else if(cur == "USD")
			pre = "$";
		else if(cur == "EUR")
			pre = "€";
		else if(cur == "JPY")
			pre = "¥";
		else if(cur == "GBP")
			pre = "£";
		else
			suf = " " + cur;
	}
	s := intlnumstr(x, minf, maxf, intlboolopt(o, "useGrouping", 1),
		intlstr(o, "signDisplay", "auto"));
	if(pre != "")
		s = pre + s;
	if(suf != "")
		s += suf;
	return mkstr(s);
}

intlgetprop(v: JsRead->V, name: string): JsRead->V
{
	o := v.o;
	c := o.cls;
	if(c == IN_DTF){
		if(name == "format")
			return bindfn(mknative(N_DTF_FORMAT), v);
		if(name == "formatToParts") return mknative(N_DTF_PARTS);
		if(name == "formatRange") return mknative(N_DTF_RANGE);
		if(name == "formatRangeToParts") return mknative(N_DTF_RANGEPARTS);
		if(name == "resolvedOptions") return mknative(N_DTF_RESOLVED);
	}
	if(c == IN_NF){
		if(name == "format")
			return bindfn(mknative(N_NF_FORMAT), v);
		if(name == "formatToParts") return mknative(N_NF_PARTS);
		if(name == "formatRange") return mknative(N_NF_RANGE);
		if(name == "formatRangeToParts")
			return mknative(N_NF_RANGEPARTS);
		if(name == "resolvedOptions") return mknative(N_NF_RESOLVED);
	}
	if(c == IN_COLL){
		if(name == "compare") return mknative(N_COLL_COMPARE);
		if(name == "resolvedOptions") return mknative(N_COLL_RESOLVED);
	}
	if(c == IN_PLURAL){
		if(name == "select") return mknative(N_PLURAL_SELECT);
		if(name == "selectRange")
			return mkn(N_PLURAL_SELECTRANGE, "selectRange");
		if(name == "resolvedOptions") return mknative(N_PLURAL_RESOLVED);
	}
	if(c == IN_LIST){
		if(name == "format") return mknative(N_LIST_FORMAT);
		if(name == "formatToParts") return mknative(N_LIST_PARTS);
		if(name == "resolvedOptions") return mknative(N_LIST_RESOLVED);
	}
	if(c == IN_RTF){
		if(name == "format") return mknative(N_RTF_FORMAT);
		if(name == "formatToParts") return mknative(N_RTF_PARTS);
		if(name == "resolvedOptions") return mknative(N_RTF_RESOLVED);
	}
	if(c == IN_SEG){
		if(name == "segment") return mknative(N_SEG_SEGMENT);
		if(name == "resolvedOptions") return mknative(N_SEG_RESOLVED);
	}
	if(c == IN_DISP){
		if(name == "of") return mknative(N_DISP_OF);
		if(name == "resolvedOptions") return mknative(N_DISP_RESOLVED);
	}
	if(c == IN_DUR){
		if(name == "format") return mknative(N_DUR_FORMAT);
		if(name == "formatToParts") return mknative(N_DUR_PARTS);
		if(name == "resolvedOptions") return mknative(N_DUR_RESOLVED);
	}
	if(c == IN_LOCALE){
		if(name == "toString") return mknative(N_LOCALE_TOSTRING);
		if(name == "maximize") return mknative(N_LOCALE_MAX);
		if(name == "minimize") return mknative(N_LOCALE_MIN);
		if(name == "getCalendars") return mknative(N_LOCALE_GETCAL);
		if(name == "getCollations") return mknative(N_LOCALE_GETCOLL);
		if(name == "getHourCycles") return mknative(N_LOCALE_GETHOUR);
		if(name == "getNumberingSystems") return mknative(N_LOCALE_GETNUM);
		if(name == "getTimeZones") return mknative(N_LOCALE_GETTZ);
		if(name == "getTextInfo") return mknative(N_LOCALE_GETTEXT);
		if(name == "getWeekInfo") return mknative(N_LOCALE_GETWEEK);
		if(name == "language") return mkstr(intllang(o.tstr, 0));
		if(name == "script"){
			t := intllang(o.tstr, 1);
			if(t == "") return mkundef();
			return mkstr(t);
		}
		if(name == "region"){
			t := intllang(o.tstr, 2);
			if(t == "") return mkundef();
			return mkstr(t);
		}
		if(name == "baseName") return mkstr(intlbasename(o.tstr));
		if(name == "calendar") return intlext(o, "ca", "gregory", 0);
		if(name == "collation") return intlext(o, "co", "default", 0);
		if(name == "hourCycle") return intlext(o, "hc", "h12", 0);
		if(name == "numberingSystem") return intlext(o, "nu", "latn", 0);
		if(name == "caseFirst") return intlext(o, "kf", "false", 0);
		if(name == "numeric"){
			x := intlext(o, "kn", "", 0);
			if(x.tag == JsRead->VSTR)
				return mkbool(strval(x) == "true");
			return mkbool(0);
		}
		if(name == "timeZone"){
			x := intlopt(o, "timeZone");
			return x;
		}
	}
	return getprop(mkobj(intlpro[intlproidx(c)]), name);
}

intllang(tag: string, want: int): string
{
	i: int;
	parts: list of string;
	n := 0;
	start := 0;
	for(i = 0; i <= len tag; i++)
		if(i == len tag || tag[i] == '-'){
			parts = tag[start:i] :: parts;
			n++;
			start = i + 1;
		}
	arr := array[n] of string;
	for(i = n - 1; i >= 0; i--){
		arr[i] = hd parts;
		parts = tl parts;
	}
	if(len arr == 0)
		return "";
	if(want == 0)
		return arr[0];
	idx := 1;
	if(want == 1){
		if(idx < len arr && len arr[idx] == 4)
			return arr[idx];
		return "";
	}
	if(idx < len arr && len arr[idx] == 4)
		idx++;
	if(idx < len arr && (len arr[idx] == 2 || len arr[idx] == 3))
		return arr[idx];
	return "";
}

intlbasename(tag: string): string
{
	out := intllang(tag, 0);
	sc := intllang(tag, 1);
	rg := intllang(tag, 2);
	if(sc != "")
		out += "-" + sc;
	if(rg != "")
		out += "-" + rg;
	return out;
}

# read a Unicode extension value ("-u-ca-gregory")
intlext(o: ref JsRead->Obj, key: string, def: string, force: int): JsRead->V
{
	ov := intlopt(o, key);
	if(ov.tag == JsRead->VSTR)
		return ov;
	tag := o.tstr;
	for(i := 0; i + 2 < len tag; i++){
		if(tag[i] == '-' && tag[i+1] == 'u' && tag[i+2] == '-'){
			j := i + 3;
			while(j + 1 < len tag){
				k := j;
				while(k < len tag && tag[k] != '-') k++;
				key2 := tag[j:k];
				if(k >= len tag)
					break;
				m := k + 1;
				while(m < len tag && tag[m] != '-') m++;
				val := tag[k+1:m];
				if(key2 == key)
					return mkstr(val);
				j = m + 1;
			}
		}
	}
	if(force)
		return mkstr(def);
	return mkundef();
}

intlliststr(v: JsRead->V): string
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_LIST)
		return strval(v.o.elems[0]);
	return strval(v);
}

intlformatlist(o: ref JsRead->Obj, lv: JsRead->V): string
{
	if(lv.tag != JsRead->VOBJ || lv.o.nkind != OK_LIST)
		typethrow("list is not iterable");
	n := lv.o.nelem;
	if(n == 0)
		return "";
	typ := intlstr(o, "type", "conjunction");
	last := " and ";
	if(typ == "disjunction")
		last = " or ";
	else if(typ == "unit")
		last = ", ";
	out := "";
	for(i := 0; i < n; i++){
		if(i > 0){
			if(i == n - 1)
				out += last;
			else
				out += ", ";
		}
		out += strval(lv.o.elems[i]);
	}
	return out;
}

intldurationstr(o: ref JsRead->Obj, dv: JsRead->V): string
{
	if(dv.tag != JsRead->VOBJ)
		typethrow("duration-like required");
	r := tdreaddur(dv);
	out := "";
	units := array[4] of {"hour", "minute", "second", "day"};
	vals := array[4] of int;
	vals[0] = int r.h; vals[1] = int r.mi;
	vals[2] = int r.s; vals[3] = int r.d;
	for(i := 0; i < 4; i++)
		if(vals[i] != 0){
			if(out != "") out += ", ";
			nm := units[i];
			v := vals[i];
			if(v != 1 && v != -1)
				nm += "s";
			out += sys->sprint("%d %s", v, nm);
		}
	if(out == "")
		out = "0 seconds";
	return out;
}

hexval(s: string): int
{
	v := 0;
	for(i := 0; i < len s; i++){
		c := s[i];
		d := -1;
		if(c >= '0' && c <= '9')
			d = int c - '0';
		else if(c >= 'a' && c <= 'f')
			d = int c - 'a' + 10;
		else if(c >= 'A' && c <= 'F')
			d = int c - 'A' + 10;
		if(d < 0)
			return -1;
		v = v * 16 + d;
	}
	return v;
}

doeval(g: ref G, rr: ref JsRead->R, src: string, mode: int,
       recv: JsRead->V): JsRead->V
{
	if(jc == nil){
		jc = load JsComp JsComp->PATH;
		if(jc != nil){
			e := jc->init();
			if(e != "")
				jc = nil;
		}
	}
	if(jc == nil)
		typethrow("eval compiler is not available");
	pf: ref JsRead->Func;
	if(mode == 1 && curfr != nil)
		pf = curfr.f;
	(f, err) := jc->compile(rr, src, mode, pf);
	if(err != ""){
		throwval = mkerr(E_SYNTAX, err);
		raise "js: throw";
	}
	oldp := evalparent;
	olds := dynstrict;
	oldnt := newtargetv;
	if(mode == 1){
		evalparent = curfr;
		dynstrict = f.jsmode & 1;
		if(curfr != nil)
			newtargetv = curfr.newt;
	}else
		newtargetv = mkundef();
	{
		rv := run(g, rr, f, nil, recv, nil);
		evalparent = oldp;
		dynstrict = olds;
		newtargetv = oldnt;
		return rv;
	} exception e {
	"*" =>
		evalparent = oldp;
		dynstrict = olds;
		newtargetv = oldnt;
		raise e;
	}
}

dynfind(fr: ref Frame, name: string): int
{
	if(fr == nil)
		return -1;
	for(i := 0; i < len fr.f.locals; i++)
		if(fr.f.locals[i].name == name)
			return i;
	return -1;
}

native(id: int, g: ref G, rr: ref JsRead->R, recv: JsRead->V, argv: array of JsRead->V): JsRead->V
{
	rej := tdreject;
	tdreject = 0;
	if(isamethodid(id) && recv.tag == JsRead->VOBJ &&
	   recv.o.nkind == OK_LIST && recv.o.takind != 0){
		tb := recv.o;
		if(tb.pval.tag == JsRead->VOBJ &&
		   tb.pval.o.nkind == OK_ABUF){
			if(tb.pval.o.tstr == "detached")
				typethrow("ArrayBuffer is detached");
			if(tb.off + tb.nelem * tabytes(tb.takind) >
			   tb.pval.o.off)
				typethrow("out of bounds");
		}
	}
	if(id == N_PRINT){
		s := "";
		if(argv != nil)
			for(i := 0; i < len argv; i++){
				if(i > 0)
					s += " ";
				s += strval(argv[i]);
			}
		sys->print("%s\n", s);
		return mkundef();
	}
	if(id == N_TIMER){
		if(argv == nil || len argv < 1)
			return mkundef();
		ms := 0;
		if(len argv >= 2 && argv[1].tag == JsRead->VINT)
			ms = argv[1].b;
		t := ref Task;
		t.kind = TK_TIMER;
		t.cb = argv[0];
		pending++;
		spawn timerproc2(ms, t);
		return mkundef();
	}
	if(id == N_FETCH){
		u := strval(argat(argv, 0));
		if(len u > 0 && u[0] == '/' && webbase != "")
			u = webbase + u;
		p := newpromise();
		j := ref FetchJob;
		j.url = u;
		j.p = p;
		pending++;
		spawn fetchproc(j);
		return p;
	}
	if(id == N_THEN){
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_PROMISE &&
		   argv != nil && len argv >= 1){
			onr := mkundef();
			if(len argv >= 2)
				onr = argv[1];
			return thenp2(recv, argv[0], onr, recv);
		}
		return newpromise();
	}
	if(id == N_CATCH){
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_PROMISE &&
		   argv != nil && len argv >= 1)
			return thenp2(recv, mkundef(), argv[0], recv);
		return newpromise();
	}
	if(id == N_TEXT){
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_RESP)
			return mkstr(recv.o.boxed);
		return mkstr("");
	}
	if(id == N_TRIM)
		return mkstr(trim(strval(recv)));
	if(id == N_LOG){
		s := "";
		if(argv != nil)
			for(i := 0; i < len argv; i++){
				if(i > 0)
					s += " ";
				s += strval(argv[i]);
			}
		sys->print("%s\n", s);
		return mkundef();
	}
	if(id == N_DATE_CTOR){
		ms := 0.0;
		if(argv == nil || len argv == 0)
			ms = nowms();
		else if(argv[0].tag == JsRead->VINT)
			ms = real argv[0].b;
		else if(argv[0].tag == JsRead->VREAL)
			ms = argv[0].r;
		else if(argv[0].tag == JsRead->VSTR)
			ms = parseiso(argv[0].s);
		o := ref JsRead->Obj;
		o.nkind = OK_DATE;
		o.dval = ms;
		o.proto = dateproto;
		spd := subproto();
		if(spd != nil)
			o.proto = spd;
		return mkobj(o);
	}
	if(id == N_DATE_NOW)
		return mkreal(nowms());
	if(id == N_DATE_PARSE)
		return mkreal(parseiso(strval(argat(argv, 0))));
	if(id == N_DATE_UTC){
		y := 0;
		mo := 1;
		d := 1;
		if(argv != nil && len argv >= 1)
			y = stridx(argv[0], 0);
		if(argv != nil && len argv >= 2)
			mo = stridx(argv[1], 0) + 1;
		if(argv != nil && len argv >= 3)
			d = stridx(argv[2], 0);
		return mkreal(real daysfrom(y, mo, d) * 86400000.0);
	}
	if(id >= N_DATE_GETTIME && id <= N_DATE_MS){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_DATE)
			typethrow("this is not a Date object");
		ms := recv.o.dval;
		if(id == N_DATE_GETTIME)
			return mkreal(ms);
		(y, mo, d, h, mi, sec, msec, wd) := dateparts(ms);
		case id {
		N_DATE_ISO =>
			return mkstr(sys->sprint("%04d-%02d-%02dT%02d:%02d:%02d.%03dZ",
				y, mo, d, h, mi, sec, msec));
		N_DATE_YEAR => return mkint(y);
		N_DATE_MONTH => return mkint(mo - 1);
		N_DATE_DAY => return mkint(d);
		N_DATE_WEEKDAY => return mkint(wd);
		N_DATE_HOURS => return mkint(h);
		N_DATE_MINS => return mkint(mi);
		N_DATE_SECS => return mkint(sec);
		N_DATE_MS => return mkint(msec);
		}
	}
	if(id == N_GEN_NEXT || id == N_GEN_RETURN || id == N_GEN_THROW){
		magic := 0;
		if(id == N_GEN_RETURN)
			magic = 1;
		else if(id == N_GEN_THROW)
			magic = 2;
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_GEN)
			typethrow("not a generator");
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_GEN){
			if(recv.o.tstr == "async")
				return agennext(g, rr, recv, argv, magic);
			if(recv.o.off >= 0 && recv.o.off < len gens &&
			   gens[recv.o.off] != nil && isasync(gens[recv.o.off].f)){
				recv.o.tstr = "async";
				return agennext(g, rr, recv, argv, magic);
			}
		}
		return gennext(g, rr, recv, argv, magic);
	}
	if(id == N_ARR_ITER){
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST ||
		   recv.tag == JsRead->VSTR){
			io := ref JsRead->Obj;
			io.nkind = OK_ITER;
			io.pval = recv;
			if(recv.tag == JsRead->VOBJ){
				io.elems = recv.o.elems;
				io.nelem = recv.o.nelem;
				io.boxed = "";
			}else
				io.boxed = recv.s;
			io.off = 0;
			return mkobj(io);
		}
		typethrow("value is not iterable");
	}
	if(id == N_ITER_RETURN){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ITER)
			typethrow("not an iterator");
		o := recv.o;
		if(o.refkind != 0)
			return mkresult(mkundef(), 1);
		o.refkind = 1;
		if(o.sfn.tag == JsRead->VOBJ &&
		   o.sfn.o.nkind == OK_ITER &&
		   o.sfn.o.refkind == 0){
			rv2 := getprop(o.sfn, "return");
			if(rv2.tag == JsRead->VFUNC || rv2.tag == VNATIVE){
				{
					callv(g, rr, rv2, o.sfn, nil);
				} exception ex {
				"js: throw" =>
					raise ex;
				* =>
					;
				}
			}
		}
		if(o.etype != 0 && o.etype != 20 &&
		   (o.pval.tag == JsRead->VOBJ ||
		    o.pval.tag == JsRead->VFUNC)){
			rv3 := getprop(o.pval, "return");
			if(rv3.tag == JsRead->VFUNC ||
			   rv3.tag == VNATIVE ||
			   (rv3.tag == JsRead->VOBJ &&
			    rv3.o.nkind == OK_BOUND)){
				res3: JsRead->V;
				{
					res3 = callv(g, rr, rv3, o.pval, nil);
				} exception ex {
				"js: throw" =>
					raise ex;
				* =>
					res3 = mkundef();
				}
				if(res3.tag == JsRead->VOBJ)
					return res3;
				typethrow("iterator return must return an object");
			}
		}
		if(o.etype == 20 && (o.pval.tag == JsRead->VOBJ ||
		   o.pval.tag == JsRead->VFUNC)){
			rv4 := getprop(o.pval, "return");
			if(rv4.tag == JsRead->VFUNC ||
			   rv4.tag == VNATIVE){
				{
					callv(g, rr, rv4, o.pval, nil);
				} exception ex {
				"js: throw" =>
					raise ex;
				* =>
					;
				}
			}
		}
		return mkresult(mkundef(), 1);
	}
	if(id == N_ITER_NEXTF){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ITER)
			typethrow("not an iterator");
		o := recv.o;
		val := mkundef();
		done := 1;
		if(o.etype == 40){
			st := o.pval.o;
			mode := int numval(st.elems[0]);
			keysl := st.elems[1].o;
			itsl := st.elems[2].o;
			donesl := st.elems[3].o;
			padl := st.elems[4].o;
			padit := st.elems[5];
			n := itsl.nelem;
			if(n == 0)
				return mkresult(mkundef(), 1);
			vals := newlist();
			anydone := 0;
			alldone := 1;
			for(i := 0; i < n; i++){
				vv := mkundef();
				if(int numval(donesl.elems[i]) != 0){
					anydone = 1;
					if(mode == 0)
						return mkresult(mkundef(), 1);
					if(mode == 2)
						typethrow("iterators have different lengths");
					vv = zip_pad(st, i);
				}else{
					nv4 := getprop(itsl.elems[i], "next");
					res4 := callv(g, rr, nv4,
						itsl.elems[i], nil);
					if(res4.tag != JsRead->VOBJ)
						typethrow("iterator must return an object");
					if(truthy(getprop(res4, "done"))){
						donesl.elems[i] = mkint(1);
						anydone = 1;
						if(mode == 0)
							return mkresult(mkundef(), 1);
						if(mode == 2)
							typethrow("iterators have different lengths");
						vv = zip_pad(st, i);
					}else{
						alldone = 0;
						vv = getprop(res4, "value");
					}
				}
				listpush(vals, vv);
			}
			if(mode != 0 && alldone && anydone)
				return mkresult(mkundef(), 1);
			if(keysl.nelem > 0){
				ro := ref JsRead->Obj;
				ro.nkind = OK_PLAIN;
				for(i := 0; i < vals.nelem && i < keysl.nelem; i++)
					setplain(ro, strval(keysl.elems[i]),
						vals.elems[i]);
				return mkresult(mkobj(ro), 0);
			}
			return mkresult(mkobj(vals), 0);
		}
		if(o.etype == 30){
			if(o.off >= len o.boxed)
				return mkresult(mkundef(), 1);
			ch := mkstr(o.boxed[o.off:o.off+1]);
			o.off++;
			return mkresult(ch, 0);
		}
		if(o.etype == 20){
			nv3 := getprop(o.pval, "next");
			if(nv3.tag != JsRead->VFUNC &&
			   nv3.tag != VNATIVE)
				typethrow("not a function");
			res3 := callv(g, rr, nv3, o.pval, nil);
			if(res3.tag != JsRead->VOBJ)
				typethrow("iterator must return an object");
			return mkresult(getprop(res3, "value"),
				truthy(getprop(res3, "done")));
		}
		if(o.etype == 10){
			(v, d) := iterstep(o.pval);
			if(d)
				return mkresult(mkundef(), 1);
			one := array[1] of JsRead->V;
			one[0] = v;
			return mkresult(callv(g, rr, o.gfn, mkundef(), one), 0);
		}
		if(o.etype == 11){
			for(;;){
				(v, d) := iterstep(o.pval);
				if(d)
					return mkresult(mkundef(), 1);
				one := array[1] of JsRead->V;
				one[0] = v;
				if(truthy(callv(g, rr, o.gfn, mkundef(), one)))
					return mkresult(v, 0);
			}
		}
		if(o.etype == 12){
			if(o.off >= o.nelem)
				return mkresult(mkundef(), 1);
			(v, d) := iterstep(o.pval);
			if(d)
				return mkresult(mkundef(), 1);
			o.off++;
			return mkresult(v, 0);
		}
		if(o.etype == 13){
			while(o.off < o.nelem){
				(v, d) := iterstep(o.pval);
				if(d)
					return mkresult(mkundef(), 1);
				o.off++;
			}
			(v, d) := iterstep(o.pval);
			if(d)
				return mkresult(mkundef(), 1);
			return mkresult(v, 0);
		}
		if(o.etype == 14){
			for(;;){
				if(o.sfn.tag == JsRead->VOBJ){
					(v, d) := iterstep(o.sfn);
					if(!d)
						return mkresult(v, 0);
					o.sfn = mkundef();
				}
				(v, d) := iterstep(o.pval);
				if(d)
					return mkresult(mkundef(), 1);
				one := array[1] of JsRead->V;
				one[0] = v;
				inner := callv(g, rr, o.gfn, mkundef(), one);
				iv := getprop(inner, "@@iterator");
				if(iv.tag == JsRead->VFUNC || iv.tag == VNATIVE)
					o.sfn = callv(g, rr, iv, inner, nil);
				else
					o.sfn = inner;
			}
		}
		if(o.etype >= 3){
			# object key/value iterators; elems holds the names
			if(o.off < o.nelem){
				kn := o.elems[o.off];
				o.off++;
				done = 0;
				if(o.etype == 5)
					val = kn;
				else if(o.etype == 4)
					val = getprop(o.pval, strval(kn));
				else{
					pair := newlist();
					listpush(pair, kn);
					listpush(pair, getprop(o.pval, strval(kn)));
					val = mkobj(pair);
				}
			}
		}else if(o.pval.tag == JsRead->VOBJ && o.pval.o.nkind == OK_LIST){
			po := o.pval.o;
			lim9 := po.nelem;
			if(po.takind != 0 && po.pval.tag == JsRead->VOBJ &&
			   po.pval.o.nkind == OK_ABUF){
				av9 := po.pval.o.off - po.off;
				if(av9 < 0)
					av9 = 0;
				av9 = av9 / tabytes(po.takind);
				if(av9 < lim9)
					lim9 = av9;
			}
			if(o.off < lim9){
				e := po.elems[o.off];
				if(o.etype == 1)
					val = mkint(o.off);
				else if(o.etype == 2){
					pair := newlist();
					listpush(pair, mkint(o.off));
					listpush(pair, e);
					val = mkobj(pair);
				}else
					val = e;
				o.off++;
				done = 0;
			}
		}else if(o.pval.tag == JsRead->VSTR){
			if(o.off < len o.pval.s){
				val = mkstr(o.pval.s[o.off:o.off+1]);
				o.off++;
				done = 0;
			}
		}
		return mkresult(val, done);
	}
	if(id == N_FUNC_CALL){
		if(argv == nil || len argv < 1)
			return callv(g, rr, recv, mkundef(), nil);
		n := len argv - 1;
		ca := array[n] of JsRead->V;
		for(i := 0; i < n; i++)
			ca[i] = argv[i+1];
		return callv(g, rr, recv, argv[0], ca);
	}
	if(id == N_FUNC_APPLY){
		thisv := mkundef();
		if(argv != nil && len argv >= 1)
			thisv = argv[0];
		if(argv != nil && len argv >= 2 &&
		   argv[1].tag != JsRead->VUNDEF && argv[1].tag != JsRead->VNULL &&
		   !(argv[1].tag == JsRead->VOBJ))
			typethrow("apply arguments must be an object");
		ca: array of JsRead->V;
		if(argv != nil && len argv >= 2 && argv[1].tag == JsRead->VOBJ &&
		   argv[1].o.nkind == OK_LIST){
			n := argv[1].o.nelem;
			ca = array[n] of JsRead->V;
			for(i := 0; i < n; i++)
				ca[i] = argv[1].o.elems[i];
		}
		return callv(g, rr, recv, thisv, ca);
	}
	if(id == N_FUNC_BIND){
		if(recv.tag != JsRead->VFUNC && recv.tag != VNATIVE &&
		   !(recv.tag == JsRead->VOBJ && (recv.o.nkind == OK_BOUND ||
		     recv.o.nkind == OK_PROXY)))
			typethrow("bind target is not callable");
		bo := ref JsRead->Obj;
		bo.nkind = OK_BOUND;
		bo.pval = recv;
		bo.gfn = mkundef();
		if(argv != nil && len argv >= 1)
			bo.gfn = argv[0];
		if(argv != nil && len argv > 1){
			n := len argv - 1;
			bo.elems = array[n] of JsRead->V;
			for(i := 0; i < n; i++)
				bo.elems[i] = argv[i+1];
			bo.nelem = n;
		}
		return mkobj(bo);
	}
	if(id == N_FUNC_HASINSTANCE){
		ct := recv;
		ov := mkundef();
		if(argv != nil && len argv >= 1)
			ov = argv[0];
		if(ct.tag == JsRead->VOBJ && ct.o.nkind == OK_BOUND){
			ct = ct.o.pval;
			if(argv == nil || len argv < 1)
				return mkbool(0);
			ov = argv[0];
		}
		if(ct.tag != JsRead->VFUNC && ct.tag != VNATIVE)
			return mkbool(0);
		if(ov.tag != JsRead->VOBJ && ov.tag != JsRead->VFUNC)
			return mkbool(0);
		pv2 := getprop(ct, "prototype");
		if(pv2.tag != JsRead->VOBJ)
			typethrow("prototype is not an object");
		if(ov.tag == JsRead->VFUNC)
			return mkbool(0);
		q2 := ov.o.proto;
		for(d2 := 0; d2 < 64 && q2 != nil; d2++){
			if(q2 == pv2.o)
				return mkbool(1);
			q2 = q2.proto;
		}
		return mkbool(0);
	}
	if(id == N_FUNCTION){
		src := "(function anonymous(";
		n := 0;
		if(argv != nil)
			n = len argv;
		for(i := 0; i + 1 < n; i++){
			if(i > 0)
				src += ",";
			src += strval(toprim(curg, currr, argv[i], "string"));
		}
		src += "\n){\n";
		if(n > 0)
			src += strval(toprim(curg, currr, argv[n-1], "string"));
		src += "\n})";
		return doeval(g, rr, src, 0, mkundef());
	}
	if(id == N_OBJ_TOSTRING){
		tag := "Object";
		if(recv.tag == JsRead->VOBJ && (recv.o == funcproto ||
		   recv.o.nkind == OK_BOUND))
			return mkstr("[object Function]");
		if(recv.tag == JsRead->VFUNC || recv.tag == VNATIVE)
			return mkstr("[object Function]");
		case recv.tag {
		JsRead->VUNDEF => tag = "Undefined";
		JsRead->VNULL => tag = "Null";
		JsRead->VBOOL => tag = "Boolean";
		JsRead->VINT or JsRead->VREAL => tag = "Number";
		JsRead->VSTR => tag = "String";
		JsRead->VBIG => tag = "BigInt";
		JsRead->VFUNC or VNATIVE => tag = "Function";
		JsRead->VOBJ =>
			case recv.o.nkind {
			OK_LIST =>
				if(recv.o.takind != 0)
					tag = taname(recv.o.takind);
				else if(recv.o.tstr == "@@args")
					tag = "Arguments";
				else
					tag = "Array";
			OK_ABUF =>
				if(recv.o.tstr == "shared")
					tag = "SharedArrayBuffer";
				else
					tag = "ArrayBuffer";
			OK_REGEX => tag = "RegExp";
			OK_BOX =>
				case recv.o.pval.tag {
				JsRead->VSTR => tag = "String";
				JsRead->VINT or JsRead->VREAL => tag = "Number";
				JsRead->VBOOL => tag = "Boolean";
				JsRead->VBIG => tag = "BigInt";
				JsRead->VOBJ =>
					if(recv.o.pval.o.nkind == OK_SYMBOL)
						tag = "Symbol";
					else
						tag = "Object";
				* => tag = "Object";
				}
			OK_PROXY =>
				pv := recv.o.pval;
				if(recv.o.refkind != 0)
					typethrow("Cannot perform 'IsArray' on a proxy that has been revoked");
				if(pv.tag == JsRead->VFUNC || pv.tag == VNATIVE)
					tag = "Function";
				else if(pv.tag == JsRead->VOBJ &&
				   pv.o.nkind == OK_LIST)
					tag = "Array";
				else{
					tt := getprop(recv, "@@toStringTag");
					if(tt.tag == JsRead->VSTR)
						return mkstr("[object " + tt.s + "]");
					tag = "Object";
				}
			OK_PLAIN =>
				if(hasplain(recv.o, "@@err"))
					tag = "Error";
				tt := getprop(recv, "@@toStringTag");
				if(tt.tag == JsRead->VSTR)
					return mkstr("[object " + tt.s + "]");
				if(!hasplain(recv.o, "@@err"))
					tag = "Object";
			OK_DATE => tag = "Date";
			OK_SYMBOL => tag = "Symbol";
			OK_DVIEW => tag = "DataView";
			OK_GEN => tag = "Generator";
			OK_PROMISE => tag = "Promise";
			OK_MAP => tag = "Map";
			OK_SET => tag = "Set";
			OK_RESP => tag = "Object";
			* => tag = "Object";
			}
		}
		return mkstr("[object " + tag + "]");
	}
	if(id == N_REG_GETFLAGS){
		# RegExp.prototype.flags is generic: it reads the individual
		# flag properties of any object
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("cannot convert to object");
		if(recv.tag != JsRead->VOBJ && recv.tag != JsRead->VFUNC &&
		   recv.tag != VNATIVE)
			typethrow("not an object");
		return mkstr(regflagsstr(recv));
	}
	if(id >= N_REG_GETG && id < N_REG_GETFLAGS){
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("cannot convert to object");
		if(recv.tag != JsRead->VOBJ && recv.tag != JsRead->VFUNC &&
		   recv.tag != VNATIVE)
			typethrow("not an object");
		if(recv.tag == JsRead->VOBJ){
			o := recv.o;
			if(o.nkind == OK_REGEX){
				case id {
				N_REG_GETG => return mkbool((o.off & 1) != 0);
				N_REG_GETI => return mkbool((o.off & 2) != 0);
				N_REG_GETM => return mkbool((o.off & 4) != 0);
				N_REG_GETS => return mkbool((o.off & 8) != 0);
				N_REG_GETU => return mkbool((o.off & 16) != 0);
				N_REG_GETV => return mkbool((o.off & 128) != 0);
				N_REG_GETY => return mkbool((o.off & 32) != 0);
				N_REG_GETD => return mkbool((o.off & 64) != 0);
				N_REG_GETSOURCE =>
					if(o.boxed == "")
						return mkstr("(?:)");
					return mkstr(o.boxed);
				}
			}
			if(o == regexproto){
				if(id == N_REG_GETSOURCE)
					return mkstr("(?:)");
				return mkundef();
			}
		}
		typethrow("RegExp getter called on incompatible receiver");
	}
	if(id == N_REGEX_CTOR){
		src := "";
		fl := "";
		if(argv != nil && len argv >= 1 &&
		   rxisregexpv(argv[0]) != 0){
			# a RegExp pattern contributes its source; its flags
			# only when no flags argument was given
			if(argv[0].tag == JsRead->VOBJ &&
			   argv[0].o.nkind == OK_REGEX){
				src = argv[0].o.boxed;
				if(argv != nil && len argv >= 2 &&
				   argv[1].tag != JsRead->VUNDEF)
					fl = symstr(argv[1]);
				else
					fl = rxflagsstr(argv[0].o.off);
			}else{
				src = strval(toprim(g, rr, argv[0], "string"));
				if(argv != nil && len argv >= 2 &&
				   argv[1].tag != JsRead->VUNDEF)
					fl = symstr(argv[1]);
			}
		}else{
			if(argv != nil && len argv >= 1 &&
			   argv[0].tag != JsRead->VUNDEF)
				src = symstr(argv[0]);
			if(argv != nil && len argv >= 2 &&
			   argv[1].tag != JsRead->VUNDEF)
				fl = symstr(argv[1]);
		}
		rv := mkregex(src, fl);
		spr := subproto();
		if(spr != nil && rv.tag == JsRead->VOBJ)
			rv.o.proto = spr;
		return rv;
	}
	if(id == N_REGEX_ESCAPE){
		av := argat(argv, 0);
		if(av.tag == JsRead->VOBJ && av.o.nkind == OK_SYMBOL)
			typethrow("Cannot convert a Symbol to a string");
		str := strval(toprim(curg, currr, av, "string"));
		out := "";
		for(i := 0; i < len str; i++){
			c := str[i];
			if(c == '^' || c == '$' || c == '\\' || c == '.' ||
			   c == '*' || c == '+' || c == '?' || c == '(' ||
			   c == ')' || c == '[' || c == ']' || c == '{' ||
			   c == '}' || c == '|' || c == '/'){
				out += "\\" + str[i:i+1];
			}else if(i == 0 && c >= '0' && c <= '9')
				out += sys->sprint("\\x%02x", int c);
			else
				out += str[i:i+1];
		}
		return mkstr(out);
	}
	if(id == N_REGEX_COMPILE){
		if(recv.tag != JsRead->VOBJ ||
		   recv.o.nkind != OK_REGEX)
			typethrow("compile requires a RegExp");
		cv0 := getprop(recv, "constructor");
		if(cv0.tag != VNATIVE || cv0.b != N_REGEX_CTOR)
			typethrow("compile called on a subclass");
		src := "";
		fl := "";
		pv := argat(argv, 0);
		fv := argat(argv, 1);
		if(pv.tag == JsRead->VOBJ && pv.o.nkind == OK_REGEX &&
		   (fv.tag == JsRead->VUNDEF)){
			src = pv.o.boxed;
			fl = rxflagsstr(pv.o.off);
		}else if(pv.tag == JsRead->VOBJ &&
		        pv.o.nkind == OK_REGEX){
			typethrow("cannot compile a RegExp with flags");
		}else{
			if(pv.tag != JsRead->VUNDEF)
				src = strval(toprim(curg, currr, pv, "string"));
			if(fv.tag != JsRead->VUNDEF)
				fl = strval(toprim(curg, currr, fv, "string"));
		}
		rv := mkregex(src, fl);
		if(hasplain(recv.o, "lastIndex") &&
		   (pfget(recv.o, "lastIndex") & P_NONWRITE) != 0)
			typethrow("lastIndex is not writable");
		recv.o.boxed = rv.o.boxed;
		recv.o.off = rv.o.off;
		recv.o.nelem = 0;
		setplain(recv.o, "lastIndex", mkint(0));
		return recv;
	}
	if(id == N_REGEX_TEST || id == N_REGEX_EXEC || id == N_REGEX_TOSTRING){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_REGEX)
			typethrow("not a RegExp");
		o := recv.o;
		if(id == N_REGEX_TOSTRING)
			return mkstr("/" + o.boxed + "/" + rxflagsstr(o.off));
		rxparse(o.boxed, o.off);
		text := symstr(argat(argv, 0));
		from := 0;
		if((o.off & 33) != 0)
			from = o.nelem;
		(st, en) := rxfind(text, from);
		if((o.off & 32) != 0 && st != from)
			st = -1;
		if(st >= 0){
			rxinput = text;
			rxlast = text[st:en];
			rxleft = text[0:st];
			rxright = text[en:];
		}
		if(id == N_REGEX_TEST || id == N_REGEX_EXEC){
			gst := (o.off & 33) != 0;
			if(gst && hasplain(o, "lastIndex")){
				rlx := getplain(o, "lastIndex");
				if((rlx.tag == JsRead->VOBJ &&
				    rlx.o.nkind == OK_ACCESSOR &&
				    !(rlx.o.sfn.tag == JsRead->VFUNC ||
				      rlx.o.sfn.tag == VNATIVE)) ||
				   (pfget(o, "lastIndex") & P_NONWRITE) != 0)
					typethrow("lastIndex is not writable");
			}
		}
		if(id == N_REGEX_TEST){
			if(st >= 0 && (o.off & 1) != 0)
				o.nelem = en;
			else if(st < 0)
				o.nelem = 0;
			return mkbool(st >= 0);
		}
		if(st < 0){
			o.nelem = 0;
			return mknull();
		}
		if((o.off & 1) != 0 || (o.off & 32) != 0)
			o.nelem = en;
		no := newlist();
		listpush(no, mkstr(text[st:en]));
		for(gi := 1; gi < rxng && gi < 64; gi++){
			if(rxsave[gi] >= 0 && rxend[gi] >= 0 &&
			   rxsave[gi] <= rxend[gi])
				listpush(no, mkstr(text[rxsave[gi]:rxend[gi]]));
			else
				listpush(no, mkundef());
		}
		dd9 := ref JsRead->Obj;
		dd9.nkind = OK_LIST;
		dd9.elems = no.elems;
		dd9.nelem = no.nelem;
		setplain(dd9, "index", mkint(st));
		gob := ref JsRead->Obj;
		gob.nkind = OK_PLAIN;
		gob.nullproto = 1;
		hasn := 0;
		for(gg := 1; gg < rxng && gg < 64; gg++)
			if(rxgnames[gg] != "")
				hasn = 1;
		if(hasn != 0){

			for(gg = 1; gg < rxng && gg < 64; gg++){
				nm9 := rxgnames[gg];
				if(nm9 == "" || hasplain(gob, nm9))
					continue;
				gp := rxnamepick(nm9);
				if(gp >= 0 && rxsave[gp] >= 0 &&
				   rxend[gp] >= rxsave[gp])
					setplain(gob, nm9,
						mkstr(text[rxsave[gp]:rxend[gp]]));
				else
					setplain(gob, nm9, mkundef());
			}
			setplain(dd9, "groups", mkobj(gob));
		}else
			setplain(dd9, "groups", mkundef());
		if((o.off & 64) != 0){
			ia := newlist();
			p0 := newlist();
			listpush(p0, mkint(st));
			listpush(p0, mkint(en));
			listpush(ia, mkobj(p0));
			for(gi = 1; gi < rxng && gi < 64; gi++){
				if(rxsave[gi] >= 0 && rxend[gi] >= rxsave[gi]){
					pi := newlist();
					listpush(pi, mkint(rxsave[gi]));
					listpush(pi, mkint(rxend[gi]));
					listpush(ia, mkobj(pi));
				}else
					listpush(ia, mkundef());
			}
			if(hasn != 0){
				gio := ref JsRead->Obj;
				gio.nkind = OK_PLAIN;
				gio.nullproto = 1;
				for(gg = 1; gg < rxng && gg < 64; gg++){
					nm8 := rxgnames[gg];
					if(nm8 == "" || hasplain(gio, nm8))
						continue;
					gp8 := rxnamepick(nm8);
					if(gp8 >= 0 && rxsave[gp8] >= 0 &&
					   rxend[gp8] >= rxsave[gp8]){
						pi8 := newlist();
						listpush(pi8, mkint(rxsave[gp8]));
						listpush(pi8, mkint(rxend[gp8]));
						setplain(gio, nm8, mkobj(pi8));
					}else
						setplain(gio, nm8, mkundef());
				}
				setplain(ia, "groups", mkobj(gio));
			}
			setplain(dd9, "indices", mkobj(ia));
		}
		d := dd9;
		setplain(d, "input", mkstr(text));
		return mkobj(d);
	}
	if(id >= N_TD_PDATE_CTOR && id <= N_TD_G_HOURSINDAY){
		if(constructing && id != N_TD_PDATE_CTOR && id != N_TD_PTIME_CTOR &&
		   id != N_TD_DURATION_CTOR && id != N_TD_INSTANT_CTOR &&
		   id != N_TD_PDT_CTOR && id != N_TD_PYM_CTOR &&
		   id != N_TD_PMD_CTOR && id != N_TD_ZDT_CTOR)
			typethrow("not a constructor");
		if((id >= N_TD_G_YEAR && id <= N_TD_G_TIMEZONEID) ||
		   id == N_TD_G_OFFSETNS || id == N_TD_G_OFFSET ||
		   id == N_TD_G_HOURSINDAY)
			return tdgetfield(recv, id);
		if(id == N_TD_PDT_CTOR){
			if(!constructing)
				typethrow("Temporal.PlainDateTime is not a function");
			y := tdint(argat(argv, 0)); mo := tdint(argat(argv, 1));
			d := tdint(argat(argv, 2)); h := tdint(argat(argv, 3));
			mi := tdint(argat(argv, 4)); se := tdint(argat(argv, 5));
			ms := tdint(argat(argv, 6)); us := tdint(argat(argv, 7));
			ns := tdint(argat(argv, 8));
			if(h < 0 || h > 23 || mi < 0 || mi > 59 ||
			   se < 0 || se > 59 || ms < 0 || ms > 999 || us < 0 || us > 999 ||
			   ns < 0 || ns > 999)
				errthrow(E_RANGE, "invalid ISO datetime");
			if(!tdvalidpdt(y, mo, d, h, mi, se, ms, us, ns))
				errthrow(E_RANGE, "invalid ISO datetime");
			o := tdnew(TD_DATETIME);
			o.ty = y; o.tm = mo; o.td = d;
			o.th = h; o.tmi = mi; o.ts = se;
			o.tms = ms; o.tus = us; o.tns = ns;
			if(argv != nil && len argv >= 10){
				tdcheckcal(argv[9]);
				cc := tdcalinput(argv[9]);
				if(cc != "")
					o.boxed = cc;
			}
			return mkobj(o);
		}
		if(id == N_TD_PDT_FROM){
			x := argat(argv, 0);
			opts0 := argat(argv, 1);
			if(tdis(x, TD_PDATE)){
				tdsetoverflow(opts0);
				r0 := tdnew(TD_DATETIME);
				r0.boxed = tdcalv(x.o);
				r0.ty = x.o.ty; r0.tm = x.o.tm; r0.td = x.o.td;
				return mkobj(r0);
			}
			if(x.tag == JsRead->VSTR || tdis(x, TD_DATETIME) ||
			   x.tag != JsRead->VOBJ){
				o := tdaspdt(x);
				tdsetoverflow(opts0);
				r := tdnew(TD_DATETIME);
				r.boxed = tdcalv(o);
				r.ty = o.ty; r.tm = o.tm; r.td = o.td;
				r.th = o.th; r.tmi = o.tmi; r.ts = o.ts;
				r.tms = o.tms; r.tus = o.tus; r.tns = o.tns;
				return mkobj(r);
			}
			o := tdpdtbag(x, opts0);
			r := tdnew(TD_DATETIME);
			r.boxed = tdcalv(o);
			r.ty = o.ty; r.tm = o.tm; r.td = o.td;
			r.th = o.th; r.tmi = o.tmi; r.ts = o.ts;
			r.tms = o.tms; r.tus = o.tus; r.tns = o.tns;
			return mkobj(r);
		}
		if(id == N_TD_PDT_ADD || id == N_TD_PDT_SUB){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DATETIME)
				typethrow("not a PlainDateTime");
			tdsetoverflow(argat(argv, 1));
			r := tdreaddur(argat(argv, 0));
			sg := 1;
			if(id == N_TD_PDT_SUB)
				sg = -1;
			o := recv.o;
			calp2 := tdcalv(o);
			mpy2 := 12;
			if(tdcalreal(calp2) == 1)
				mpy2 = tdcalmonths(calp2);
			months := sg * int (r.y * big mpy2 + r.mo);
			ny: int;
			nm: int;
			nd: int;
			if(tdcalreal(calp2) == 1){
				(cy2, cm2, cd2) := tdi2c(calp2, o.ty, o.tm, o.td);
				(cny2, cnm2, cnd2) := tdcaladdup(calp2, cy2, cm2, cd2,
					sg * int r.y, sg * int r.mo);
				(ny, nm, nd) = tdc2i(calp2, cny2, cnm2, cnd2);
			}else{
				(ny, nm, nd) = tdaddmonths(o.ty, o.tm, o.td, months);
			}
			day0 := daysfrom(ny, nm, nd) + sg * int (r.w * big 7 + r.d);
			daylen := big 86400000000000;
			base := big day0 * daylen +
				big ((o.th * 3600 + o.tmi * 60 + o.ts)) * big 1000000000 +
				big (o.tms * 1000000 + o.tus * 1000 + o.tns);
			delta := ((r.h * big 3600 + r.mi * big 60 + r.s) * big 1000000000 +
				(r.ms * big 1000000 + r.us * big 1000 + r.ns)) * big sg;
			tot := base + delta;
			fd := tot / daylen;
			rem := tot - fd * daylen;
			if(rem < big 0){
				fd--;
				rem += daylen;
			}
			(fy, fm, fdd) := civilfrom(int fd);
			h := int (rem / big 3600000000000);
			rem = rem - big h * big 3600000000000;
			mi := int (rem / big 60000000000);
			rem = rem - big mi * big 60000000000;
			se := int (rem / big 1000000000);
			frac := int (rem - big se * big 1000000000);
			if(!tdvalidpdt(fy, fm, fdd, h, mi, se,
			   frac / 1000000, frac / 1000 % 1000, frac % 1000))
				errthrow(E_RANGE, "datetime out of range");
			o2 := tdnew(TD_DATETIME);
			o2.boxed = tdcalv(o);
			o2.ty = fy; o2.tm = fm; o2.td = fdd;
			o2.th = h; o2.tmi = mi; o2.ts = se;
			o2.tms = frac / 1000000; o2.tus = frac / 1000 % 1000;
			o2.tns = frac % 1000;
			return mkobj(o2);
		}
		if(id == N_TD_PDT_WITH){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DATETIME)
				typethrow("not a PlainDateTime");
			x := argat(argv, 0);
			if(x.tag != JsRead->VOBJ || x.o.nkind == OK_SYMBOL)
				typethrow("with requires an object");
			o := recv.o;
			calp := tdcalv(o);
			if(x.o.cls >= TD_PDATE && x.o.cls <= TD_ZDT)
				typethrow("temporal object is not a property bag");
			cvf3 := getprop(x, "calendar");
			if(cvf3.tag != JsRead->VUNDEF)
				typethrow("calendar is not allowed in with");
			tzf3 := getprop(x, "timeZone");
			if(tzf3.tag != JsRead->VUNDEF)
				typethrow("timeZone is not allowed in with");
			if(calp == "iso8601"){
				(dvy, hdy) := tdbagpi(x, "day");
				(hrv, hhr) := tdbagpi(x, "hour");
				(usv, hus2) := tdbagpi(x, "microsecond");
				(msv, hms2) := tdbagpi(x, "millisecond");
				(miv, hmi2) := tdbagpi(x, "minute");
				(mov, hmo) := tdbagpi(x, "month");
				(mcx, hmc, mlp) := tdbagmc(x);
				(nsv, hns2) := tdbagpi(x, "nanosecond");
				(secv, hsec2) := tdbagpi(x, "second");
				(yv2, hy2) := tdbagpi(x, "year");
				if(hdy == 0 && hhr == 0 && hus2 == 0 &&
				   hms2 == 0 && hmi2 == 0 && hmo == 0 &&
				   hmc == 0 && hns2 == 0 && hsec2 == 0 &&
				   hy2 == 0)
					typethrow("no fields provided");
				if(hdy != 0 && dvy < 1)
					errthrow(E_RANGE, "invalid day");
				if(hmo != 0 && mov < 1)
					errthrow(E_RANGE, "invalid month");
				tdobjopts(argat(argv, 1));
				ovf3 := tdoptstr(argat(argv, 1),
					"overflow", "constrain");
				tdreject = 0;
				if(ovf3 == "reject")
					tdreject = 1;
				ty := o.ty; tmo := o.tm; tdd := o.td;
				th := o.th; tmi := o.tmi; tse := o.ts;
				tms := o.tms; tus := o.tus; tns := o.tns;
				if(hy2 != 0)
					ty = yv2;
				if(hmo != 0)
					tmo = mov;
				if(hmc != 0){
					if(hmo != 0 && mcx != mov)
						errthrow(E_RANGE,
						  "month and monthCode conflict");
					if(mcx < 1 || mcx > 12 ||
					   (mlp != 0 && mcx != 2))
						errthrow(E_RANGE,
						  "invalid monthCode");
					tmo = mcx;
				}
				if(hdy != 0)
					tdd = dvy;
				if(hhr != 0)
					th = hrv;
				if(hmi2 != 0)
					tmi = miv;
				if(hsec2 != 0)
					tse = secv;
				if(hms2 != 0)
					tms = msv;
				if(hus2 != 0)
					tus = usv;
				if(hns2 != 0)
					tns = nsv;
				if(hmo != 0 && tmo < 1)
					errthrow(E_RANGE, "invalid month");
				if(tdd < 1)
					errthrow(E_RANGE, "invalid day");
				if(tse == 60){
					if(tdreject != 0)
						errthrow(E_RANGE,
						  "invalid second");
					tse = 59;
				}
				if(tdreject != 0 && (tmo > 12 ||
				   th > 23 || th < 0 || tmi > 59 || tmi < 0 ||
				   tse > 59 || tse < 0 || tms > 999 ||
				   tms < 0 || tus > 999 || tus < 0 ||
				   tns > 999 || tns < 0 ||
				   !tdvalid(ty, tmo, tdd)))
					errthrow(E_RANGE, "invalid datetime");
				(cy3, cm3, cd3) := tdclampdate(ty, tmo, tdd);
				if(th < 0) th = 0;
				if(th > 24) th = 24;
				if(tmi < 0) tmi = 0;
				if(tmi > 59) tmi = 59;
				if(tse < 0) tse = 0;
				if(tse > 59) tse = 59;
				if(tms < 0) tms = 0;
				if(tms > 999) tms = 999;
				if(tus < 0) tus = 0;
				if(tus > 999) tus = 999;
				if(tns < 0) tns = 0;
				if(tns > 999) tns = 999;
				dinc2 := 0;
				if(th == 24){
					if(tmi != 0 || tse != 0 || tms != 0 ||
					   tus != 0 || tns != 0)
						errthrow(E_RANGE,
						  "invalid time");
					th = 0;
					dinc2 = 1;
				}
				if(dinc2 != 0){
					zq := daysfrom(cy3, cm3, cd3) + 1;
					(zyq, zmq, zdq) := civilfrom(zq);
					cy3 = zyq; cm3 = zmq; cd3 = zdq;
				}
				if(!tdvalidpdt(cy3, cm3, cd3, th, tmi,
				   tse, tms, tus, tns))
					errthrow(E_RANGE,
					 "datetime is outside the representable range");
				rr3 := tdnew(TD_DATETIME);
				rr3.ty = cy3; rr3.tm = cm3; rr3.td = cd3;
				rr3.th = th; rr3.tmi = tmi; rr3.ts = tse;
				rr3.tms = tms; rr3.tus = tus; rr3.tns = tns;
				return mkobj(rr3);
			}
			tdsetoverflow(argat(argv, 1));
			y := o.ty; mo := o.tm; d := o.td;
			if(tdcalreal(calp) == 1)
				(y, mo, d) = tdi2c(calp, y, mo, d);
			else if(calp == "buddhist")
				y = y + 543;
			else if(calp == "roc")
				y = y - 1911;
			oy := y;
			oreg := mo;
			oisl := 0;
			if(calp == "hebrew" || calp == "chinese" ||
			   calp == "dangi")
				(oreg, oisl) = tchregof(calp, y, mo);
			h := o.th; mi := o.tmi; se := o.ts;
			ms := o.tms; us := o.tus; ns := o.tns;
			v := getprop(x, "year"); if(v.tag != JsRead->VUNDEF) y = tdint(v);
			ecv := getprop(x, "era");
			ecy := getprop(x, "eraYear");
			if((ecv.tag != JsRead->VUNDEF) !=
			   (ecy.tag != JsRead->VUNDEF))
				typethrow("era and eraYear must be provided together");
			if((calp == "chinese" || calp == "dangi") &&
			   (ecv.tag != JsRead->VUNDEF ||
			    ecy.tag != JsRead->VUNDEF))
				typethrow("calendar does not support eras");
			if(ecv.tag == JsRead->VSTR && ecy.tag != JsRead->VUNDEF)
				y = tderatocal(ecv.s, tdint(ecy), calp);
			v = getprop(x, "month"); if(v.tag != JsRead->VUNDEF) mo = tdint(v);
			else if(tdmonthcode(x) > 0) mo = tdcodeof(calp, y, x);
			if(getprop(x, "month").tag != JsRead->VUNDEF &&
			   tdmonthcode(x) > 0 && tdcodeof(calp, y, x) != mo)
				errthrow(E_RANGE, "month and monthCode conflict");
			if(getprop(x, "month").tag == JsRead->VUNDEF &&
			   tdmonthcode(x) <= 0 && y != oy &&
			   (calp == "hebrew" || calp == "chinese" ||
			    calp == "dangi")){
				nm := tchnumof(calp, y, oreg, oisl);
				if(nm == 0){
					if(tdreject != 0)
						errthrow(E_RANGE,
						  "leap month does not exist");
					nm = tdmissmonth(calp, y, oreg);
				}
				mo = nm;
			}
			v = getprop(x, "day"); if(v.tag != JsRead->VUNDEF) d = tdint(v);
			if(tdcalreal(calp) == 1){
				mnc := tdcalmonthsy(calp, y);
				if(mo > mnc){
					if(tdreject != 0)
						errthrow(E_RANGE, "invalid date");
					mo = mnc;
				}
				dimc := tdcaldim(calp, y, mo);
				if(d > dimc){
					if(tdreject != 0)
						errthrow(E_RANGE, "invalid date");
					d = dimc;
				}
				(y, mo, d) = tdc2i(calp, y, mo, d);
			}else if(calp == "buddhist")
				y = y - 543;
			else if(calp == "roc")
				y = y + 1911;
			v = getprop(x, "hour"); if(v.tag != JsRead->VUNDEF) h = tdint(v);
			v = getprop(x, "minute"); if(v.tag != JsRead->VUNDEF) mi = tdint(v);
			v = getprop(x, "second"); if(v.tag != JsRead->VUNDEF) se = tdint(v);
			v = getprop(x, "millisecond"); if(v.tag != JsRead->VUNDEF) ms = tdint(v);
			v = getprop(x, "microsecond"); if(v.tag != JsRead->VUNDEF) us = tdint(v);
			v = getprop(x, "nanosecond"); if(v.tag != JsRead->VUNDEF) ns = tdint(v);
			if(!tdvalid(y, mo, d)){
				if(tdreject != 0)
					errthrow(E_RANGE, "invalid date");
				(y, mo, d) = tdclampdate(y, mo, d);
				if(!tdvalid(y, mo, d))
					errthrow(E_RANGE, "invalid date");
			}
			o2 := tdnew(TD_DATETIME);
			o2.ty = y; o2.tm = mo; o2.td = d;
			o2.th = h; o2.tmi = mi; o2.ts = se;
			o2.tms = ms; o2.tus = us; o2.tns = ns;
			o2.boxed = calp;
			return mkobj(o2);
		}
		if(id == N_TD_PDT_UNTIL || id == N_TD_PDT_SINCE){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DATETIME)
				typethrow("not a PlainDateTime");
			pb := tdaspdt(argat(argv, 0));
			popts := argat(argv, 1);
			tdobjopts(popts);
			psmallest := tdnormunit(tdoptstr(popts, "smallestUnit", "nanosecond"));
			plargest := tdnormunit(tdoptstr(popts, "largestUnit", "auto"));
			plargest = tdautolargest(plargest, psmallest, "day");
			pinc := tdoptinc(popts);
			pmode := tdoptstr(popts, "roundingMode", "trunc");
			if(id == N_TD_PDT_SINCE)
				pmode = tdnegmode(pmode);
			if(id == N_TD_PDT_SINCE)
				return tdnegv(tddiffdt(recv.o, pb,
					plargest, psmallest, pinc, pmode));
			return tddiffdt(recv.o, pb, plargest, psmallest, pinc, pmode);
		}
		if(id == N_TD_PDT_TODATE){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DATETIME)
				typethrow("not a PlainDateTime");
			d0 := tdmkdate(recv.o.ty, recv.o.tm, recv.o.td);
			d0.o.boxed = tdcalv(recv.o);
			return d0;
		}
		if(id == N_TD_PDT_TOTIME){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DATETIME)
				typethrow("not a PlainDateTime");
			return tdmktime(recv.o.th, recv.o.tmi, recv.o.ts,
				recv.o.tms, recv.o.tus, recv.o.tns);
		}
		if(id == N_TD_ZDT_CTOR){
			if(!constructing)
				typethrow("Temporal.ZonedDateTime is not a function");
			x := argat(argv, 0);
			if(x.tag != JsRead->VBIG)
				typethrow("epochNanoseconds must be a BigInt");
			z := tdtzid(argat(argv, 1));
			(csec, cnsec) := v2ep(x);
			tdvalidsec(csec);
			zv2 := tdzdt_new(csec, cnsec, z);
			cv2 := argat(argv, 2);
			if(cv2.tag != JsRead->VUNDEF){
				if(cv2.tag == JsRead->VOBJ)
					cv2 = toprim(curg, currr, cv2, "string");
				if(cv2.tag != JsRead->VSTR)
					typethrow("calendar must be a string");
				cc2 := tdcalcanon(cv2.s);
				if(cc2 != "iso8601")
					zv2.o.boxed = cc2;
			}
			return zv2;
		}
		if(id == N_TD_ZDT_FROM){
			x := argat(argv, 0);
			if(x.tag != JsRead->VOBJ && x.tag != JsRead->VSTR &&
			   x.tag != JsRead->VFUNC && x.tag != VNATIVE)
				typethrow("item must be a string or object");
			opts := argat(argv, 1);
			zone := "";
			ofsopt := "reject";
			istr := x.tag == JsRead->VSTR;
			if(tdis(x, TD_ZDT)){
				tdobjopts(opts);
				tdoptstr(opts, "disambiguation", "compatible");
				tdoptstr(opts, "offset", "reject");
				tdoptstr(opts, "overflow", "constrain");
				o := tdnew(TD_ZDT);
				o.tsec = x.o.tsec; o.tnsec = x.o.tnsec;
				o.tstr = x.o.tstr;
				o.boxed = tdcalv(x.o);
				tdzdt_fill(o);
				return mkobj(o);
			}
			if(x.tag == JsRead->VSTR){
				tdcheckannots(x.s);
				tdcheckcalannots(x.s);
				sx := x.s;
				for(;;){
					if(len sx == 0 || sx[len sx-1] != ']')
						break;
					lb := -1;
					for(i := len sx - 1; i >= 0; i--)
						if(sx[i] == '['){
							lb = i;
							break;
						}
					if(lb < 0)
						break;
					zn := sx[lb+1:len sx-1];
					if(len zn > 0 && zn[0] == '!')
						zn = zn[1:];
					iskey := 0;
					for(zi := 0; zi < len zn; zi++)
						if(zn[zi] == '=')
							iskey = 1;
					if(iskey == 0 && zn != "" && zone == "")
						zone = zn;
					sx = sx[0:lb];
				}
				if(zone == "")
					errthrow(E_RANGE, "timeZone is required");
				tdchecktz(mkstr(zone));
				hadf := tdhasoff(sx);
				fsec: big;
				fnsec: int;
				ok: int;
				hastime := 0;
				for(ti := 0; ti < len sx; ti++)
					if(sx[ti] == 'T' || sx[ti] == 't' ||
					   sx[ti] == ' ')
						hastime = 1;
				if(hastime == 0){
					(y0, mo0, d0, okd) := tdparse_date(sx);
					if(okd == 0)
						errthrow(E_RANGE,
						  "invalid zoned datetime string");
					if(!tdvalid(y0, mo0, d0))
						errthrow(E_RANGE,
						  "invalid zoned datetime string");
					fsec = big daysfrom(y0, mo0, d0) *
						big 86400;
					fnsec = 0;
					ok = 1;
					hadf = 0;
				}else{
					(fsec, fnsec, ok) = tdparse_instant(sx, 0);
					if(!ok)
						errthrow(E_RANGE,
						  "invalid zoned datetime string");
				}
				if(istr){
					# options are read only after the string parsed
					tdobjopts(opts);
					tdoptstr(opts, "disambiguation",
						"compatible");
					ofsopt = tdoptstr(opts, "offset",
						"reject");
					ovf := tdoptstr(opts, "overflow",
						"constrain");
					tdreject = 0;
					if(ovf == "reject")
						tdreject = 1;
				}
				if(hadf != 0)
					fsec = tdzstrresolve(sx, zone, ofsopt,
						hadf, fsec);
				else{
					(lsecf, foff2) := tzutc(zone, fsec);
					fsec = lsecf;
				}
				tdvalidsec(fsec);
				zv0 := tdzdt_new(fsec, fnsec, zone);
				ccz := tdcalinput(x);
				if(ccz != "")
					zv0.o.boxed = ccz;
				return zv0;
			}
			if(x.tag == JsRead->VOBJ){
				(bag9, zone9, offstr9, hasoff9) :=
					tdzdtbag(x, opts);
				ofsopt = tdbagofs;
				zone = zone9;
				o := bag9;
				ccz2 := tdcalv(o);
				(lsec, lnsec) := tdmkep(daysfrom(o.ty, o.tm,
					o.td), o.th, o.tmi, o.ts, o.tms,
					o.tus, o.tns, 0);
				(vsec, voff) := tzutc(zone, lsec);
				if(hasoff9 != 0){
					offs := offstr9;
					(offsec, offok) := tdparse_offset(offs);
					if(offok == 0)
						errthrow(E_RANGE, "invalid offset string");
					if(ofsopt == "use")
						vsec = lsec - big offsec;
					else if(ofsopt == "reject"){
						if(offsec != tzoffsetat(zone, vsec))
							errthrow(E_RANGE,
							  "offset does not match time zone");
					}
				}
				vnsec := lnsec;
				tdvalidsec(vsec);
				zv2 := tdzdt_new(vsec, vnsec, zone);
				if(ccz2 != "")
					zv2.o.boxed = ccz2;
				return zv2;
			}
			typethrow("cannot convert to ZonedDateTime");
		}
		if(id == N_TD_ZDT_ADD || id == N_TD_ZDT_SUB){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_ZDT)
				typethrow("not a ZonedDateTime");
			tdsetoverflow(argat(argv, 1));
			r := tdreaddur(argat(argv, 0));
			sg := 1;
			if(id == N_TD_ZDT_SUB)
				sg = -1;
			o := recv.o;
			calza := tdcalv(o);
			mpyz := 12;
			if(tdcalreal(calza) == 1)
				mpyz = tdcalmonths(calza);
			months := sg * int (r.y * big mpyz + r.mo);
			ny: int;
			nm: int;
			nd: int;
			if(tdcalreal(calza) == 1){
				(cyz, cmz, cdz) := tdi2c(calza, o.ty, o.tm, o.td);
				(cnyz, cnmz, cndz) := tdcaladdup(calza, cyz, cmz, cdz,
					sg * int r.y, sg * int r.mo);
				(ny, nm, nd) = tdc2i(calza, cnyz, cnmz, cndz);
			}else{
				(ny, nm, nd) = tdaddmonths(o.ty, o.tm, o.td, months);
			}
			day0 := daysfrom(ny, nm, nd) + sg * int (r.w * big 7 + r.d);
			(lseca, lnseca) := tdmkep(day0, o.th, o.tmi, o.ts,
				o.tms, o.tus, o.tns, 0);
			(asec, aoff) := tzutc(o.tstr, lseca);
			ansec := lnseca;
			timns := (r.h * big 3600 + r.mi * big 60 + r.s) * big 1000000000 +
				r.ms * big 1000000 + r.us * big 1000 + r.ns;
			(dsec, dnsec) := tdbig2ep(timns * big sg);
			nsec2 := ansec + dnsec;
			q2 := tfloorb(big nsec2, big 1000000000);
			asec = asec + dsec + q2;
			nsec2 = nsec2 - int q2 * 1000000000;
			tdvalidsec(asec);
			azv := tdzdt_new(asec, nsec2, o.tstr);
			azv.o.boxed = tdcalv(o);
			return azv;
		}
		if(id == N_TD_ZDT_WITH){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_ZDT)
				typethrow("not a ZonedDateTime");
			tdsetoverflow(argat(argv, 1));
			tdoptstr(argat(argv, 1), "disambiguation", "compatible");
			tdoptstr(argat(argv, 1), "offset", "reject");
			x := argat(argv, 0);
			if(x.tag != JsRead->VOBJ || x.o.nkind == OK_SYMBOL ||
			   x.o.nkind == OK_LIST)
				typethrow("with requires an object");
			o := recv.o;
			# convert to local datetime, apply fields, rebuild
			lo := tdnew(TD_DATETIME);
			calz := tdcalv(o);
			lo.ty = o.ty; lo.tm = o.tm; lo.td = o.td;
			if(tdcalreal(calz) == 1){
				(cyz, cmz, cdz) := tdi2c(calz, lo.ty,
					lo.tm, lo.td);
				lo.ty = cyz; lo.tm = cmz; lo.td = cdz;
			}
			else if(calz == "buddhist")
				lo.ty = lo.ty + 543;
			else if(calz == "roc")
				lo.ty = lo.ty - 1911;
			oyz := lo.ty;
			oregz := lo.tm;
			oislz := 0;
			if(calz == "hebrew" || calz == "chinese" ||
			   calz == "dangi")
				(oregz, oislz) = tchregof(calz, lo.ty,
					lo.tm);
			lo.th = o.th; lo.tmi = o.tmi; lo.ts = o.ts;
			lo.tms = o.tms; lo.tus = o.tus; lo.tns = o.tns;
			if(x.tag == JsRead->VOBJ){
				v := getprop(x, "year"); if(v.tag != JsRead->VUNDEF) lo.ty = tdint(v);
				ezv := getprop(x, "era");
				ezy := getprop(x, "eraYear");
				if((ezv.tag != JsRead->VUNDEF) !=
				   (ezy.tag != JsRead->VUNDEF))
					typethrow("era and eraYear must be provided together");
				if((calz == "chinese" ||
				    calz == "dangi") &&
				   (ezv.tag != JsRead->VUNDEF ||
				    ezy.tag != JsRead->VUNDEF))
					typethrow("calendar does not support eras");
				if(ezv.tag == JsRead->VSTR && ezy.tag != JsRead->VUNDEF)
					lo.ty = tderatocal(ezv.s, tdint(ezy), calz);
				v = getprop(x, "month"); if(v.tag != JsRead->VUNDEF) lo.tm = tdint(v);
				else if(tdmonthcode(x) > 0) lo.tm = tdcodeof(calz, lo.ty, x);
				if(getprop(x, "month").tag != JsRead->VUNDEF &&
				   tdmonthcode(x) > 0 &&
				   tdcodeof(calz, lo.ty, x) != lo.tm)
					errthrow(E_RANGE, "month and monthCode conflict");
				if(getprop(x, "month").tag ==
				   JsRead->VUNDEF && tdmonthcode(x) <= 0 &&
				   lo.ty != oyz && (calz == "hebrew" ||
				   calz == "chinese" || calz == "dangi")){
					nmz := tchnumof(calz, lo.ty,
						oregz, oislz);
					if(nmz == 0){
						if(tdreject != 0)
							errthrow(E_RANGE,
							"leap month does not exist");
						nmz = tdmissmonth(calz,
							lo.ty, oregz);
					}
					lo.tm = nmz;
				}
				v = getprop(x, "day"); if(v.tag != JsRead->VUNDEF) lo.td = tdint(v);
				v = getprop(x, "hour"); if(v.tag != JsRead->VUNDEF) lo.th = tdint(v);
				v = getprop(x, "minute"); if(v.tag != JsRead->VUNDEF) lo.tmi = tdint(v);
				v = getprop(x, "second"); if(v.tag != JsRead->VUNDEF) lo.ts = tdint(v);
				v = getprop(x, "millisecond"); if(v.tag != JsRead->VUNDEF) lo.tms = tdint(v);
				v = getprop(x, "microsecond"); if(v.tag != JsRead->VUNDEF) lo.tus = tdint(v);
				v = getprop(x, "nanosecond"); if(v.tag != JsRead->VUNDEF) lo.tns = tdint(v);
			}
			if(tdcalreal(calz) == 1){
				mnc := tdcalmonthsy(calz, lo.ty);
				if(lo.tm > mnc){
					if(tdreject != 0)
						errthrow(E_RANGE, "invalid date");
					lo.tm = mnc;
				}
				dimc := tdcaldim(calz, lo.ty, lo.tm);
				if(lo.td > dimc){
					if(tdreject != 0)
						errthrow(E_RANGE, "invalid date");
					lo.td = dimc;
				}
				(iyz, imz, idz) := tdc2i(calz, lo.ty,
					lo.tm, lo.td);
				lo.ty = iyz; lo.tm = imz; lo.td = idz;
			}else if(calz == "buddhist")
				lo.ty = lo.ty - 543;
			else if(calz == "roc")
				lo.ty = lo.ty + 1911;
			if(!tdvalid(lo.ty, lo.tm, lo.td)){
				if(tdreject != 0)
					errthrow(E_RANGE, "invalid date");
				(cly, clm, cld) := tdclampdate(lo.ty,
					lo.tm, lo.td);
				lo.ty = cly; lo.tm = clm; lo.td = cld;
				if(!tdvalid(lo.ty, lo.tm, lo.td))
					errthrow(E_RANGE, "invalid date");
			}
			(lsecw, lnsecw) := tdmkep(daysfrom(lo.ty, lo.tm,
				lo.td), lo.th, lo.tmi, lo.ts, lo.tms,
				lo.tus, lo.tns, 0);
			(wsec, woff) := tzutc(o.tstr, lsecw);
			wnsec := lnsecw;
			tdvalidsec(wsec);
			wzv := tdzdt_new(wsec, wnsec, o.tstr);
			wzv.o.boxed = calz;
			return wzv;
		}
		if(id == N_TD_ZDT_UNTIL || id == N_TD_ZDT_SINCE){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_ZDT)
				typethrow("not a ZonedDateTime");
			zb := tdaszdt(argat(argv, 0), recv.o.tstr);
			zopts := argat(argv, 1);
			tdobjopts(zopts);
			zsmallest := tdnormunit(tdoptstr(zopts, "smallestUnit", "nanosecond"));
			zlargest := tdnormunit(tdoptstr(zopts, "largestUnit", "auto"));
			zlargest = tdautolargest(zlargest, zsmallest, "hour");
			zinc := tdoptinc(zopts);
			zmode := tdoptstr(zopts, "roundingMode", "trunc");
			if(id == N_TD_ZDT_SINCE)
				zmode = tdnegmode(zmode);
			if(tdunitrank(zlargest) == 0 || tdunitrank(zsmallest) == 0)
				errthrow(E_RANGE, "invalid unit");
			if(tdunitrank(zsmallest) > tdunitrank(zlargest))
				errthrow(E_RANGE, "invalid unit");
			if(tdunitrank(zlargest) >= 7){
				# calendar-unit differences use zone-aware boundaries
				if(id == N_TD_ZDT_SINCE)
					return tdnegv(tddiffzdtz(recv.o, zb,
						zlargest, zsmallest, zinc, zmode));
				return tddiffzdtz(recv.o, zb, zlargest,
					zsmallest, zinc, zmode);
			}
			if(tdunitrank(zlargest) <= 6){
				if(id == N_TD_ZDT_SINCE)
					return tdnegv(tddiffzdtns(recv.o, zb,
						zlargest, zsmallest, zinc, zmode));
				return tddiffzdtns(recv.o, zb, zlargest,
					zsmallest, zinc, zmode);
			}
			if(id == N_TD_ZDT_SINCE)
				return tdnegv(tddiffzdt(recv.o, zb, zlargest,
					zsmallest, zinc, zmode));
			return tddiffzdt(recv.o, zb, zlargest, zsmallest,
				zinc, zmode);
		}
		if(id == N_TD_ZDT_TOINST){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_ZDT)
				typethrow("not a ZonedDateTime");
			o := tdnew(TD_INSTANT);
			o.tsec = recv.o.tsec; o.tnsec = recv.o.tnsec;
			o.tstr = "UTC";
			return mkobj(o);
		}
		if(id == N_TD_ZDT_TODATE){
			d1 := tdmkdate(recv.o.ty, recv.o.tm, recv.o.td);
			d1.o.boxed = tdcalv(recv.o);
			return d1;
		}
		if(id == N_TD_ZDT_TOTIME){
			return tdmktime(recv.o.th, recv.o.tmi, recv.o.ts,
				recv.o.tms, recv.o.tus, recv.o.tns);
		}
		if(id == N_TD_ZDT_TOPDT){
			o := tdnew(TD_DATETIME);
			o.boxed = tdcalv(recv.o);
			o.ty = recv.o.ty; o.tm = recv.o.tm; o.td = recv.o.td;
			o.th = recv.o.th; o.tmi = recv.o.tmi; o.ts = recv.o.ts;
			o.tms = recv.o.tms; o.tus = recv.o.tus; o.tns = recv.o.tns;
			return mkobj(o);
		}
		if(id == N_TD_PYM_CTOR){
			if(!constructing)
				typethrow("Temporal.PlainYearMonth is not a function");
			y := tdint(argat(argv, 0));
			mo := tdint(argat(argv, 1));
			if(!tdvalid(y, mo, 1))
				errthrow(E_RANGE, "invalid ISO year-month");
			o := tdnew(TD_PYM);
			o.ty = y; o.tm = mo; o.td = 1;
			if(argv != nil && len argv >= 3 &&
			   argv[2].tag != JsRead->VUNDEF){
				tdcheckcal(argv[2]);
				cc := tdcalinput(argv[2]);
				if(cc != "")
					o.boxed = cc;
			}
			if(argv != nil && len argv >= 4 &&
			   argv[3].tag != JsRead->VUNDEF)
				o.td = tdint(argv[3]);
			if(!tdvalid(y, mo, o.td))
				errthrow(E_RANGE, "invalid ISO year-month");
			return mkobj(o);
		}
		if(id == N_TD_PYM_FROM){
			x := argat(argv, 0);
			tdsetoverflow(argat(argv, 1));
			if(tdis(x, TD_PYM)){
				o := tdnew(TD_PYM);
				o.ty = x.o.ty; o.tm = x.o.tm; o.td = x.o.td;
				o.boxed = tdcalv(x.o);
				return mkobj(o);
			}
			if(x.tag == JsRead->VSTR){
				tmp := tdaspym2(x);
				y := tmp.ty;
				mo := tmp.tm;
				if(tdreject != 0){
					if(mo < 1 || mo > 12 || !tdvalidym(y, mo))
						errthrow(E_RANGE, "invalid ISO year-month");
				}else{
					if(mo < 1) mo = 1;
					if(mo > 12) mo = 12;
					if(!tdvalidym(y, mo)){
						if(y < -271821) y = -271821;
						if(y > 275760) y = 275760;
						if(!tdvalidym(y, mo)) mo = 9;
						if(!tdvalidym(y, mo)) mo = 4;
					}
				}
				o := tdnew(TD_PYM);
				o.ty = y; o.tm = mo; o.td = 1;
				cc := tdcalinput(x);
				if(cc != "")
					o.boxed = cc;
				return mkobj(o);
			}
			if(x.tag == JsRead->VOBJ){
				caly := tdcalinput(x);
				if(caly == "")
					caly = "iso8601";
				yv := getprop(x, "year");
				mv := getprop(x, "month");
				if(yv.tag == JsRead->VUNDEF){
					ev := getprop(x, "era");
					eyv := getprop(x, "eraYear");
					if(ev.tag == JsRead->VSTR && eyv.tag != JsRead->VUNDEF)
						yv = mkint(yv2iso(ev.s, tdint(eyv), caly));
					else
						typethrow("year and month are required");
				}
				if(mv.tag == JsRead->VUNDEF && tdmonthcode(x) <= 0)
					typethrow("year and month are required");
				y := tdyear2iso(tdint(yv), caly);
				mo := 0;
				if(mv.tag != JsRead->VUNDEF){
					if(tdmonthcode(x) > 0 && tdmonthcode(x) != tdint(mv))
						errthrow(E_RANGE, "month and monthCode conflict");
					mo = tdint(mv);
				}else
					mo = tdmonthcode(x);
				maxm := tdmaxmonth(caly);
				maxn := 12;
				if(tdcalreal(caly) == 1)
					maxn = tdcalmonthsy(caly, y);
				if(tdmonthcode(x) > 0 &&
				   (tdmonthcode(x) > maxm ||
				    (tdmonthcode_isL(x) != 0 &&
				     tdleapcal(caly) == 0)))
					errthrow(E_RANGE, "invalid monthCode");
				if(mo < 1)
					errthrow(E_RANGE, "invalid month");
				if(mv.tag != JsRead->VUNDEF && mo > maxn){
					if(tdreject != 0)
						errthrow(E_RANGE, "invalid month");
					mo = maxn;
				}
				refd := 1;
				if(tdcalreal(caly) == 1){
					if(mv.tag == JsRead->VUNDEF &&
					   tdmonthcode(x) > 0 &&
					   (caly == "hebrew" ||
					    caly == "chinese" ||
					    caly == "dangi")){
						regm := tdmonthcode(x);
						islm := tdmonthcode_isL(x);
						nmm := tchnumof(caly, y,
							regm, islm);
						if(nmm == 0)
							errthrow(E_RANGE,
							  "leap month does not exist");
						mo = nmm;
					}
					(iy, im, id) := tdc2i(caly, y, mo, 1);
					if(caly == "hebrew" &&
					   tdmonthcode(x) > 0){
						want := "M" + tdpad(tdmonthcode(x), 2);
						if(tdmonthcode_isL(x) != 0)
							want += "L";
						(cy2, cm2, cd2) := tdi2c(caly, iy, im, id);
						if(tdcmcode(caly, cy2, cm2) != want)
							errthrow(E_RANGE,
							  "invalid monthCode");
					}
					y = iy; mo = im; refd = id;
				}
				if(!tdvalidym(y, mo))
					errthrow(E_RANGE, "invalid ISO year-month");
				o := tdnew(TD_PYM);
				o.ty = y; o.tm = mo; o.td = refd;
				if(caly != "")
					o.boxed = caly;
				return mkobj(o);
			}
			typethrow("cannot convert to PlainYearMonth");
		}
		if(id == N_TD_PYM_ADD || id == N_TD_PYM_SUB){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PYM)
				typethrow("not a PlainYearMonth");
			tdsetoverflow(argat(argv, 1));
			r := tdreaddur(argat(argv, 0));
			sg := 1;
			if(id == N_TD_PYM_SUB)
				sg = -1;
			calym := tdcalv(recv.o);
			mpyy := 12;
			if(tdcalreal(calym) == 1)
				mpyy = tdcalmonths(calym);
			months := sg * int (r.y * big mpyy + r.mo);
			ny: int;
			nm: int;
			nd: int;
			if(tdcalreal(calym) == 1){
				(cyy, cmy, cdy) := tdi2c(calym, recv.o.ty,
					recv.o.tm, recv.o.td);
				(cnyy, cnmy, cndy) := tdcaladdup(calym, cyy, cmy, cdy,
					sg * int r.y, sg * int r.mo);
				(ny, nm, nd) = tdc2i(calym, cnyy, cnmy, cndy);
			}else{
				(ny, nm, nd) = tdaddmonths(recv.o.ty, recv.o.tm,
					recv.o.td, months);
			}
			if(!tdvalidym(ny, nm))
				errthrow(E_RANGE, "invalid ISO year-month");
			o := tdnew(TD_PYM);
			o.ty = ny; o.tm = nm; o.td = nd;
			o.boxed = tdcalv(recv.o);
			return mkobj(o);
		}
		if(id == N_TD_PYM_WITH){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PYM)
				typethrow("not a PlainYearMonth");
			tdsetoverflow(argat(argv, 1));
			x := argat(argv, 0);
			if(x.tag != JsRead->VOBJ || x.o.nkind == OK_SYMBOL ||
			   x.o.nkind == OK_LIST)
				typethrow("with requires an object");
			o := recv.o;
			calp := tdcalv(o);
			y := o.ty; mo := o.tm;
			refd := o.td;
			if(tdcalreal(calp) == 1)
				(y, mo, refd) = tdi2c(calp, y, mo, refd);
			else if(calp == "buddhist")
				y = y + 543;
			else if(calp == "roc")
				y = y - 1911;
			oyp := y;
			oregp := mo;
			oislp := 0;
			if(calp == "hebrew" || calp == "chinese" ||
			   calp == "dangi")
				(oregp, oislp) = tchregof(calp, y, mo);
			if(x.tag == JsRead->VOBJ){
				v := getprop(x, "year");
				if(v.tag != JsRead->VUNDEF) y = tdint(v);
				epv := getprop(x, "era");
				epy := getprop(x, "eraYear");
				if((epv.tag != JsRead->VUNDEF) !=
				   (epy.tag != JsRead->VUNDEF))
					typethrow("era and eraYear must be provided together");
				if((calp == "chinese" || calp == "dangi") &&
				   (epv.tag != JsRead->VUNDEF ||
				    epy.tag != JsRead->VUNDEF))
					typethrow("calendar does not support eras");
				if(epv.tag == JsRead->VSTR && epy.tag != JsRead->VUNDEF)
					y = tderatocal(epv.s, tdint(epy), calp);
				v = getprop(x, "month");
				if(v.tag != JsRead->VUNDEF) mo = tdint(v);
				else if(tdmonthcode(x) > 0) mo = tdcodeof(calp, y, x);
				if(v.tag != JsRead->VUNDEF && tdmonthcode(x) > 0 &&
				   tdcodeof(calp, y, x) != mo)
					errthrow(E_RANGE, "month and monthCode conflict");
				if(v.tag == JsRead->VUNDEF &&
				   tdmonthcode(x) <= 0 && y != oyp &&
				   (calp == "hebrew" || calp == "chinese" ||
				    calp == "dangi")){
					nmp := tchnumof(calp, y, oregp,
						oislp);
					if(nmp == 0){
						if(tdreject != 0)
							errthrow(E_RANGE,
							"leap month does not exist");
						nmp = tdmissmonth(calp,
							y, oregp);
					}
					mo = nmp;
				}
			}
			if(tdcalreal(calp) == 1){
				(iy, im, id) := tdc2i(calp, y, mo, refd);
				y = iy; mo = im; refd = id;
			}else if(calp == "buddhist")
				y = y - 543;
			else if(calp == "roc")
				y = y + 1911;
			if(!tdvalidym(y, mo))
				errthrow(E_RANGE, "invalid ISO year-month");
			o2 := tdnew(TD_PYM);
			o2.ty = y; o2.tm = mo; o2.td = refd;
			o2.boxed = calp;
			return mkobj(o2);
		}
		if(id == N_TD_PYM_UNTIL || id == N_TD_PYM_SINCE){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PYM)
				typethrow("not a PlainYearMonth");
			x := argat(argv, 0);
			oth: ref JsRead->Obj;
			if(tdis(x, TD_PYM))
				oth = x.o;
			else if(x.tag == JsRead->VSTR || x.tag == JsRead->VOBJ)
				oth = tdaspym2(x);
			else
				typethrow("cannot convert to PlainYearMonth");
			a := recv.o;
			calm := tdcalv(a);
			if(calm != tdcalv(oth))
				errthrow(E_RANGE, "calendars must match");
			opts := argat(argv, 1);
			tdobjopts(opts);
			lu := tdnormunit(tdoptstr(opts, "largestUnit", "auto"));
			su := tdnormunit(tdoptstr(opts, "smallestUnit", ""));
			inc := tdoptinc(opts);
			mode := tdoptstr(opts, "roundingMode", "trunc");
			if(id == N_TD_PYM_SINCE)
				mode = tdnegmode(mode);
			if(lu != "auto" && lu != "year" && lu != "month")
				errthrow(E_RANGE, "invalid largestUnit");
			if(su != "" && su != "year" && su != "month")
				errthrow(E_RANGE, "invalid smallestUnit");
			pa := tdnew(TD_PDATE);
			pa.ty = a.ty; pa.tm = a.tm; pa.td = a.td;
			pa.boxed = calm;
			pb := tdnew(TD_PDATE);
			pb.ty = oth.ty; pb.tm = oth.tm; pb.td = oth.td;
			pb.boxed = calm;
			dvm := tddate_until(pa, pb, "month");
			ddm := tdreaddur(dvm);
			mi := int ddm.mo;
			dvy := tddate_until(pa, pb, "year");
			ddy := tdreaddur(dvy);
			byears := int ddy.y;
			bmonths := int ddy.mo;
			ay := a.ty; am := a.tm; ad := a.td;
			if(calm != "iso8601")
				(ay, am, ad) = tdi2c(calm, ay, am, ad);
			mpy := tdcalmonthsy(calm, ay);
			r := ref Dur;
			if(su == "year"){
				tot := real byears +
					real bmonths / real mpy;
				rv := tdroundrealf(tot, real inc, mode);
				r.y = big trealint(rv);
			}else if(su == "month" && inc > 1){
				nm := trealint(tdroundrealf(real mi,
					real inc, mode));
				if(lu == "month")
					r.mo = big nm;
				else{
					r.y = big (nm / mpy);
					r.mo = big (nm % mpy);
				}
			}else if(lu == "month")
				r.mo = big mi;
			else{
				r.y = big byears;
				r.mo = big bmonths;
			}
			dvv2 := tdmkdur(r);
			if(id == N_TD_PYM_SINCE)
				dvv2 = tdnegv(dvv2);
			return dvv2;
		}
		if(id == N_TD_PYM_TODATE){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PYM)
				typethrow("not a PlainYearMonth");
			d := 1;
			x := argat(argv, 0);
			if(x.tag == JsRead->VOBJ){
				v := getprop(x, "day");
				if(v.tag != JsRead->VUNDEF) d = tdint(v);
			}
			pc := tdcalv(recv.o);
			cy := recv.o.ty; cm := recv.o.tm; cd := recv.o.td;
			if(pc != "iso8601")
				(cy, cm, cd) = tdi2c(pc, cy, cm, cd);
			if(tdcalreal(pc) == 1 &&
			   (d < 1 || d > tdcaldim(pc, cy, cm)))
				errthrow(E_RANGE, "invalid date");
			(iy, im, id) := tdc2i(pc, cy, cm, d);
			if(!tdvalid(iy, im, id))
				errthrow(E_RANGE, "invalid date");
			dv := tdmkdate(iy, im, id);
			dv.o.boxed = pc;
			return dv;
		}
		if(id == N_TD_PMD_CTOR){
			if(!constructing)
				typethrow("Temporal.PlainMonthDay is not a function");
			mo := tdint(argat(argv, 0));
			d := tdint(argat(argv, 1));
			ry := 1972;
			cal := "";
			if(argv != nil && len argv >= 3 &&
			   argv[2].tag != JsRead->VUNDEF){
				tdcheckcal(argv[2]);
				cal = tdcalinput(argv[2]);
			}
			if(argv != nil && len argv >= 4 &&
			   argv[3].tag != JsRead->VUNDEF)
				ry = tdint(argv[3]);
			if(!tdvalid(ry, mo, d))
				errthrow(E_RANGE, "invalid ISO month-day");
			o := tdnew(TD_PMD);
			o.ty = ry; o.tm = mo; o.td = d;
			o.boxed = cal;
			return mkobj(o);
		}
		if(id == N_TD_PMD_FROM){
			x := argat(argv, 0);
			if(tdis(x, TD_PMD)){
				tdsetoverflow(argat(argv, 1));
				o := tdnew(TD_PMD);
				o.tm = x.o.tm; o.td = x.o.td; o.ty = x.o.ty;
				o.boxed = tdcalv(x.o);
				return mkobj(o);
			}
			if(x.tag == JsRead->VSTR){
				tdcheckannots(x.s);
				tdcheckcalannots(x.s);
				tdnouz(x.s);
				tdcheckdtpart(x.s);
				ssv := tdstripannot(x.s);
				for(siv := 0; siv < len ssv; siv++)
					if(ssv[siv] == 'T' || ssv[siv] == 't' ||
					   ssv[siv] == ' '){
						ssv = ssv[0:siv];
						break;
					}
				(yv0, mv0, dv0, okv0) := tdparse_date(ssv);
				if(okv0 != 0 &&
				   (mv0 < 1 || mv0 > 12 || dv0 < 1 ||
				    dv0 > tddim(yv0, mv0)))
					errthrow(E_RANGE,
						"invalid month-day");
				(mo, d, ok) := tdparse_md(x.s);
				if(ok == 0)
					errthrow(E_RANGE, "invalid month-day");
				ty := 1972;
				if(!tdvalid(ty, mo, d))
					errthrow(E_RANGE, "invalid month-day");
				cc := tdcalinput(x);
				if(cc != "" && cc != "iso8601"){
					hasyear := 0;
					ss2 := tdstripannot(x.s);
					for(si2 := 0; si2 < len ss2; si2++)
						if(ss2[si2] == 'T' ||
						   ss2[si2] == 't' ||
						   ss2[si2] == ' '){
							ss2 = ss2[0:si2];
							break;
						}
					(yy2, mo3, dd3, oky2) :=
						tdparse_date(ss2);
					if(oky2 != 0){
						hasyear = 1;
						if(yy2 < -271821 ||
						   yy2 > 275760 ||
						   !tdvalid(yy2, mo3, dd3))
							errthrow(E_RANGE,
							  "invalid month-day");
					}
					if(hasyear == 0)
						errthrow(E_RANGE,
						  "non-ISO month-day string needs a year");
				}
				tdsetoverflow(argat(argv, 1));
				o := tdnew(TD_PMD);
				o.ty = ty; o.tm = mo; o.td = d;
				if(cc != "")
					o.boxed = cc;
				return mkobj(o);
			}
			if(x.tag == JsRead->VOBJ){
				calp := tdcalinput(x);
				if(calp == "")
					calp = "iso8601";
				dv := getprop(x, "day");
				hasday := dv.tag != JsRead->VUNDEF;
				d := 0;
				if(hasday)
					d = tdint(dv);
				mv := getprop(x, "month");
				hasm := mv.tag != JsRead->VUNDEF;
				m := 0;
				if(hasm)
					m = tdint(mv);
				(mcv, hasmc, mcl) := tdmonthcodefull(x, 1);
				if(hasm != 0 && m < 1)
					errthrow(E_RANGE, "invalid month");
				if(hasday != 0 && d < 1)
					errthrow(E_RANGE, "invalid day");
				yv := getprop(x, "year");
				ry := 1972;
				if(yv.tag != JsRead->VUNDEF)
					ry = tdint(yv);
				tdsetoverflow(argat(argv, 1));
				if(hasday == 0 || (hasmc == 0 && hasm == 0))
					typethrow("month and day are required");
				if(hasmc != 0 &&
				   (mcv < 1 || mcv > tdmaxmonth(calp) ||
				    (mcl != 0 && tdleapcal(calp) == 0)))
					errthrow(E_RANGE, "invalid monthCode");
				if(hasmc != 0 && hasm != 0 && mcv != m)
					errthrow(E_RANGE,
						"month and monthCode conflict");
				mo := m;
				if(hasmc != 0)
					mo = mcv;
				if(hasday == 0 || mo <= 0)
					typethrow("month and day are required");
				if(calp != "iso8601" && calp != "gregory" &&
				   calp != "japanese" && calp != "buddhist" &&
				   calp != "roc"){
					(rf, rm, rd, rok) := tdpmdref(calp, x, mo,
						d, 1 - tdreject);
					if(rok == 0)
						errthrow(E_RANGE, "invalid month-day");
					o := tdnew(TD_PMD);
					o.ty = rf; o.tm = rm; o.td = rd;
					o.boxed = calp;
					return mkobj(o);
				}
				if(tdreject != 0){
					if(!tdvalid(ry, mo, d))
						errthrow(E_RANGE, "invalid month-day");
				}else{
					if(mo < 1) mo = 1;
					if(mo > tdmaxmonth(calp))
						mo = tdmaxmonth(calp);
					if(d < 1) d = 1;
					dim := tddim(ry, mo);
					if(d > dim) d = dim;
				}
				o := tdnew(TD_PMD);
				o.ty = 1972; o.tm = mo; o.td = d;
				o.boxed = calp;
				return mkobj(o);
			}
			typethrow("cannot convert to PlainMonthDay");
		}
		if(id == N_TD_PMD_WITH){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PMD)
				typethrow("not a PlainMonthDay");
			tdsetoverflow(argat(argv, 1));
			x := argat(argv, 0);
			if(x.tag != JsRead->VOBJ || x.o.nkind == OK_SYMBOL ||
			   x.o.nkind == OK_LIST)
				typethrow("with requires an object");
			calpw := tdcalv(recv.o);
			if(calpw != "iso8601" && calpw != "gregory" &&
			   calpw != "japanese" && calpw != "buddhist" &&
			   calpw != "roc"){
				(cyw, cmw, cdw) := tdi2c(calpw,
					recv.o.ty, recv.o.tm, recv.o.td);
				srcw := x;
				if(tdmonthcode(x) <= 0){
					so := ref JsRead->Obj;
					so.nkind = OK_PLAIN;
					setplain(so, "monthCode",
						mkstr(tdcmcode(calpw, cyw, cmw)));
					srcw = mkobj(so);
				}
				dw := cdw;
				dvw := getprop(x, "day");
				if(dvw.tag != JsRead->VUNDEF)
					dw = tdint(dvw);
				mnw := 0;
				mvw := getprop(x, "month");
				if(mvw.tag != JsRead->VUNDEF)
					mnw = tdint(mvw);
				(rfw, rmw, rdw, rokw) := tdpmdref(calpw, srcw,
					mnw, dw, 1 - tdreject);
				if(rokw == 0)
					errthrow(E_RANGE, "invalid month-day");
				ow := tdnew(TD_PMD);
				ow.ty = rfw; ow.tm = rmw; ow.td = rdw;
				ow.boxed = calpw;
				return mkobj(ow);
			}
			mo := recv.o.tm; d := recv.o.td;
			if(x.tag == JsRead->VOBJ){
				v := getprop(x, "month");
				if(v.tag != JsRead->VUNDEF) mo = tdint(v);
				else if(tdmonthcode(x) > 0) mo = tdmonthcode(x);
				v = getprop(x, "day");
				if(v.tag != JsRead->VUNDEF) d = tdint(v);
			}
			if(!tdvalid(1972, mo, d)){
				if(tdreject != 0)
					errthrow(E_RANGE, "invalid month-day");
				(cmo, cd, czz) := tdclampdate(1972, mo, d);
				mo = cmo; d = cd;
			}
			o := tdnew(TD_PMD);
			o.ty = 1972; o.tm = mo; o.td = d;
			o.boxed = calpw;
			return mkobj(o);
		}
		if(id == N_TD_PMD_TODATE){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PMD)
				typethrow("not a PlainMonthDay");
			y := 1972;
			x := argat(argv, 0);
			if(x.tag == JsRead->VOBJ){
				v := getprop(x, "year");
				if(v.tag != JsRead->VUNDEF) y = tdint(v);
			}
			if(!tdvalid(y, recv.o.tm, recv.o.td))
				errthrow(E_RANGE, "invalid date");
			return tdmkdate(y, recv.o.tm, recv.o.td);
		}
		if(id == N_TD_WITHCAL){
			if(recv.tag != JsRead->VOBJ || recv.o.cls < TD_PDATE ||
			   recv.o.cls > TD_ZDT || recv.o.cls == TD_INSTANT ||
			   recv.o.cls == TD_DURATION)
				typethrow("not a calendar-aware Temporal object");
			cv := argat(argv, 0);
			cal := "";
			if(cv.tag == JsRead->VSTR)
				cal = cv.s;
			else if(cv.tag == JsRead->VOBJ && cv.o.cls >= TD_PDATE &&
				cv.o.cls <= TD_ZDT)
				cal = "iso8601";
			else
				typethrow("invalid calendar");
			cal = tdcalcanon(cal);
			if(cal == "")
				errthrow(E_RANGE, "invalid calendar");
			co := tdclone(recv.o);
			co.boxed = cal;
			return mkobj(co);
		}
		if(id == N_TD_ZDT_WITHTZ){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_ZDT)
				typethrow("not a ZonedDateTime");
			tv := argat(argv, 0);
			tz := tdtzid(tv);
			if(tz == "")
				errthrow(E_RANGE, "invalid time zone");
			zo := tdclone(recv.o);
			zo.tstr = tz;
			tdzdt_fill(zo);
			return mkobj(zo);
		}
		if(id == N_TD_PDATE_CTOR){
			if(!constructing)
				typethrow("Temporal.PlainDate is not a function");
			y := tdint(argat(argv, 0));
			mo := tdint(argat(argv, 1));
			d := tdint(argat(argv, 2));
			if(!tdvalid(y, mo, d))
				errthrow(E_RANGE, "invalid ISO date");
			o := tdnew(TD_PDATE);
			o.ty = y; o.tm = mo; o.td = d;
			if(argv != nil && len argv >= 4){
				tdcheckcal(argv[3]);
				cc := tdcalinput(argv[3]);
				if(cc != "")
					o.boxed = cc;
			}
			return mkobj(o);
		}
		if(id == N_TD_PTIME_CTOR){
			if(!constructing)
				typethrow("Temporal.PlainTime is not a function");
			h := tdint(argat(argv, 0));
			mi := tdint(argat(argv, 1));
			se := tdint(argat(argv, 2));
			ms := tdint(argat(argv, 3));
			us := tdint(argat(argv, 4));
			ns := tdint(argat(argv, 5));
			if(h < 0 || h > 23 || mi < 0 || mi > 59 || se < 0 || se > 59 ||
			   ms < 0 || ms > 999 || us < 0 || us > 999 || ns < 0 || ns > 999)
				errthrow(E_RANGE, "invalid time");
			return tdmktime(h, mi, se, ms, us, ns);
		}
		if(id == N_TD_DURATION_CTOR){
			if(!constructing)
				typethrow("Temporal.Duration is not a function");
			r := ref Dur;
			r.y = tdfieldbig(argat(argv, 0), 4294967296.0);
			r.mo = tdfieldbig(argat(argv, 1), 4294967296.0);
			r.w = tdfieldbig(argat(argv, 2), 4294967296.0);
			r.d = tdintbig(argat(argv, 3));
			r.h = tdintbig(argat(argv, 4));
			r.mi = tdintbig(argat(argv, 5));
			r.s = tdintbig(argat(argv, 6));
			r.ms = tdintbig(argat(argv, 7));
			r.us = tdintbig(argat(argv, 8));
			r.ns = tdintbig(argat(argv, 9));
			tdchkdur(r);
			return tdmkdur(r);
		}
		if(id == N_TD_INSTANT_CTOR){
			if(!constructing)
				typethrow("Temporal.Instant is not a function");
			x := tdtobig(argat(argv, 0));
			(sec, nsec) := v2ep(x);
			tdvalidsec(sec);
			o := tdnew(TD_INSTANT);
			o.tsec = sec; o.tnsec = nsec;
			o.tstr = "UTC";
			return mkobj(o);
		}
		if(id == N_TD_PDATE_FROM){
			x := argat(argv, 0);
			opts0 := argat(argv, 1);
			if(tdis(x, TD_PDATE)){
				tdsetoverflow(opts0);
				o := tdnew(TD_PDATE);
				o.ty = x.o.ty; o.tm = x.o.tm; o.td = x.o.td;
				o.boxed = tdcalv(x.o);
				return mkobj(o);
			}
			if(tdis(x, TD_DATETIME)){
				tdsetoverflow(opts0);
				o := tdnew(TD_PDATE);
				o.ty = x.o.ty; o.tm = x.o.tm; o.td = x.o.td;
				o.boxed = tdcalv(x.o);
				return mkobj(o);
			}
			if(x.tag == JsRead->VSTR || tdis(x, TD_ZDT)){
				o := tdasdate(x);
				tdsetoverflow(opts0);
				r := tdnew(TD_PDATE);
				r.ty = o.ty; r.tm = o.tm; r.td = o.td;
				r.boxed = tdcalv(o);
				return mkobj(r);
			}
			o := tdpdbag(x, opts0);
			r := tdnew(TD_PDATE);
			r.ty = o.ty; r.tm = o.tm; r.td = o.td;
			r.boxed = tdcalv(o);
			return mkobj(r);
		}
		if(id == N_TD_PTIME_FROM){
			tdsetoverflow(argat(argv, 1));
			x := argat(argv, 0);
			o := tdastime(x);
			return tdmktime(o.th, o.tmi, o.ts, o.tms, o.tus, o.tns);
		}
		if(id == N_TD_DURATION_FROM){
			x := argat(argv, 0);
			if(x.tag == JsRead->VSTR || (x.tag == JsRead->VOBJ && !tdis(x, TD_DURATION)) || tdis(x, TD_DURATION)){
				r := tdreaddur(x);
				return tdmkdur(r);
			}
			typethrow("cannot convert to Duration");
		}
		if(id == N_TD_INSTANT_FROM){
			x := argat(argv, 0);
			if(tdis(x, TD_INSTANT))
				return x;
			(sec, nsec) := tdasinstantv(x);
			o := tdnew(TD_INSTANT);
			o.tsec = sec; o.tnsec = nsec;
			o.tstr = "UTC";
			return mkobj(o);
		}
		if(id == N_TD_INST_ADD || id == N_TD_INST_SUB){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_INSTANT)
				typethrow("not an Instant");
			ir := tdreaddur(argat(argv, 0));
			if(ir.y != big 0 || ir.mo != big 0 || ir.w != big 0)
				errthrow(E_RANGE, "years, months, and weeks are not allowed");
			isg := 1;
			if(id == N_TD_INST_SUB)
				isg = -1;
			(dsec, dnsec) := tdbig2ep(tddurns(ir));
			nsec := recv.o.tnsec + isg * dnsec;
			q := tfloorb(big nsec, big 1000000000);
			sec := recv.o.tsec + big isg * dsec + q;
			nsec = nsec - int q * 1000000000;
			tdvalidsec(sec);
			io := tdnew(TD_INSTANT);
			io.tsec = sec; io.tnsec = nsec;
			io.tstr = "UTC";
			return mkobj(io);
		}
		if(id == N_TD_INST_UNTIL || id == N_TD_INST_SINCE){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_INSTANT)
				typethrow("not an Instant");
			iav := argat(argv, 0);
			bsec: big;
			bnsec: int;
			(bsec, bnsec) = tdasinstantv(iav);
			iopts := argat(argv, 1);
			tdobjopts(iopts);
			ilargest := tdnormunit(tdoptstr(iopts, "largestUnit", "auto"));
			ismallest := tdnormunit(tdoptstr(iopts, "smallestUnit", "nanosecond"));
			ilargest = tdautolargest(ilargest, ismallest, "second");
			iinc := tdoptinc(iopts);
			imode := tdoptstr(iopts, "roundingMode", "trunc");
			if(id == N_TD_INST_SINCE)
				imode = tdnegmode(imode);
			ilr := tdunitrank(ilargest);
			isr := tdunitrank(ismallest);
			if(isr == 0 || ilr == 0 || isr > ilr)
				errthrow(E_RANGE, "invalid unit");
			if(ilr > 6 || isr > 6)
				errthrow(E_RANGE, "largestUnit must be hour or smaller");
			ds := bsec - recv.o.tsec;
			dn := bnsec - recv.o.tnsec;
			if(dn < 0){
				dn = dn + 1000000000;
				ds = ds - big 1;
			}
			if(dn >= 1000000000){
				dn = dn - 1000000000;
				ds = ds + big 1;
			}
			if(ds < big 9000000000 && ds > big -9000000000){
				idiff := ds * big 1000000000 + big dn;
				idiff = tdroundto(idiff, tdunitns(ismallest) * big iinc, imode);
				dvv := tdmkdur(tdmkdurns(idiff, ilr, isr));
				if(id == N_TD_INST_SINCE)
					dvv = tdnegv(dvv);
				return dvv;
			}
			if(isr < 4)
				isr = 4;
			unit := tdunitns(ismallest) / big 1000000000 * big iinc;
			rd := tdroundsecs(ds, dn, unit, imode);
			dvv2 := tdmkdur(tdmkdursec(rd, 0, ilr, isr));
			if(id == N_TD_INST_SINCE)
				dvv2 = tdnegv(dvv2);
			return dvv2;
		}
		if(id == N_TD_INST_ROUND){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_INSTANT)
				typethrow("not an Instant");
			iropts := argat(argv, 0);
			if(iropts.tag == JsRead->VUNDEF)
				typethrow("options is required");
			iropts = tdroundarg(iropts);
			tdroundopts(iropts);
			irsmall := tdnormunit(tdoptstr(iropts, "smallestUnit", ""));
			irsr := tdunitrank(irsmall);
			if(irsr == 0 || irsr > 6)
				errthrow(E_RANGE, "invalid smallestUnit");
			irinc := tdoptinc(iropts);
			irinc = tdcheckincday(irinc, irsmall);
			irmode := tdoptstr(iropts, "roundingMode", "halfExpand");
			unit := tdunitns(irsmall) * big irinc;
			isec := recv.o.tsec;
			ins := recv.o.tnsec;
			if(unit >= big 1000000000){
				isec = tdroundsecsap(isec, ins, unit / big 1000000000, irmode);
				ins = 0;
			}else{
				ins = int tdroundtoap(big ins, unit, irmode);
				if(ins >= 1000000000){
					isec = isec + big 1;
					ins = ins - 1000000000;
				}
			}
			isec = tdvalidsec(isec);
			iro := tdnew(TD_INSTANT);
			iro.tsec = isec; iro.tnsec = ins;
			iro.tstr = "UTC";
			return mkobj(iro);
		}
		if(id == N_TD_PTIME_ROUND){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PTIME)
				typethrow("not a PlainTime");
			tropts := tdroundarg(argat(argv, 0));
			tdroundopts(tropts);
			trsmall := tdnormunit(tdoptstr(tropts, "smallestUnit", ""));
			trsr := tdunitrank(trsmall);
			if(trsr == 0 || trsr > 6)
				errthrow(E_RANGE, "invalid smallestUnit");
			trinc := tdoptinc(tropts);
			trinc = tdcheckinc(trinc, trsmall);
			trmode := tdoptstr(tropts, "roundingMode", "halfExpand");
			tbase := big (recv.o.th * 3600 + recv.o.tmi * 60 + recv.o.ts) *
				big 1000000000 +
				big (recv.o.tms * 1000000 + recv.o.tus * 1000 + recv.o.tns);
			tbase = tdroundtoap(tbase, tdunitns(trsmall) * big trinc, trmode);
			tbase = tbase % big 86400000000000;
			if(tbase < big 0)
				tbase = tbase + big 86400000000000;
			th := int (tbase / big 3600000000000);
			trem := tbase - big th * big 3600000000000;
			tmi := int (trem / big 60000000000);
			trem = trem - big tmi * big 60000000000;
			tse := int (trem / big 1000000000);
			tfr := int (trem - big tse * big 1000000000);
			return tdmktime(th, tmi, tse, tfr / 1000000, tfr / 1000 % 1000, tfr % 1000);
		}
		if(id == N_TD_ZDT_ROUND){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_ZDT)
				typethrow("not a ZonedDateTime");
			zropts := tdroundarg(argat(argv, 0));
			tdroundopts(zropts);
			zrsmall := tdnormunit(tdoptstr(zropts, "smallestUnit", ""));
			zrsr := tdunitrank(zrsmall);
			if(zrsr == 0 || zrsr > 7)
				errthrow(E_RANGE, "invalid smallestUnit");
			zrinc := tdoptinc(zropts);
			zrinc = tdcheckinc(zrinc, zrsmall);
			if(zrsmall == "day" &&
			   (zrinc >= 24 || 24 % zrinc != 0))
				errthrow(E_RANGE, "invalid roundingIncrement");
			zrmode := tdoptstr(zropts, "roundingMode", "halfExpand");
			zunit := tdunitns(zrsmall) * big zrinc;
			zsec := recv.o.tsec;
			zns := recv.o.tnsec;
			if(zrsmall == "day" && zrinc == 1 &&
			   zsec < big 9000000000 && zsec > -big 9000000000){
				# a day in a zone is 23, 24 or 25 hours long
				zd0 := daysfrom(recv.o.ty, recv.o.tm, recv.o.td);
				(zs0, zo0) := tzutc(recv.o.tstr,
					big zd0 * big 86400);
				(zs1, zo1) := tzutc(recv.o.tstr,
					big (zd0 + 1) * big 86400);
				zdlen := (zs1 - zs0) * big 1000000000;
				if(zdlen > big 0){
					zrel := (zsec - zs0) * big 1000000000 +
						big zns;
					zrr := tdroundtoap(zrel, zdlen, zrmode);
					zsec = zs0 + zrr / big 1000000000;
					zns = int (zrr % big 1000000000);
				}
			}else if(zunit >= big 1000000000){
				zsec = tdroundsecsap(zsec, zns, zunit / big 1000000000, zrmode);
				zns = 0;
			}else{
				zns = int tdroundtoap(big zns, zunit, zrmode);
				if(zns >= 1000000000){
					zsec = zsec + big 1;
					zns = zns - 1000000000;
				}
			}
			tdvalidsec(zsec);
			rzv := tdzdt_new(zsec, zns, recv.o.tstr);
			rzv.o.boxed = tdcalv(recv.o);
			return rzv;
		}
		if(id == N_TD_DUR_TOTAL){
			tdbrand(recv, "Duration");
			dr := tdreaddur(recv);
			dopts := argat(argv, 0);
			dunit := "";
			if(dopts.tag != JsRead->VSTR && dopts.tag != JsRead->VOBJ &&
			   dopts.tag != JsRead->VFUNC && dopts.tag != VNATIVE)
				typethrow("total requires a unit");
			if(dopts.tag == JsRead->VOBJ &&
			   dopts.o.nkind == OK_SYMBOL)
				typethrow("options must be an object");
			rel4x := mkundef();
			if(dopts.tag == JsRead->VOBJ)
				rel4x = getprop(dopts, "relativeTo");
			if(dopts.tag == JsRead->VSTR)
				dunit = dopts.s;
			else if(dopts.tag == JsRead->VOBJ){
				duv := getprop(dopts, "unit");
				if(duv.tag == JsRead->VOBJ &&
				   duv.o.nkind == OK_SYMBOL)
					typethrow("unit cannot convert to a string");
				if(duv.tag != JsRead->VUNDEF)
					dunit = strval(toprim(curg, currr,
						duv, "string"));
			}
			dunit = tdnormunit(dunit);
			dur := tdunitrank(dunit);
			if(dur == 0)
				errthrow(E_RANGE, "invalid unit");
			if(dr.ovf != 0 && dr.wn != nil && dur <= 4){
				un := tdunitns(dunit);
				if(un == big 1 || un == big 1000 ||
				   un == big 1000000 || un == big 1000000000){
					(qt, rt) := wbdivd(dr.wn, un);
					totr := wb2real(qt);
					if(dr.wn.neg != 0)
						totr = totr - real rt / real un;
					else
						totr = totr + real rt / real un;
					return mkreal(totr);
				}
				(qs, rs9) := wbdivd(dr.wn, big 1000000000);
				secr := wb2real(qs);
				if(dr.wn.neg != 0)
					secr = secr - real rs9 / 1.0e9;
				else
					secr = secr + real rs9 / 1.0e9;
				if(dunit == "minute")
					return mkreal(secr / 60.0);
				if(dunit == "hour")
					return mkreal(secr / 3600.0);
				if(dunit == "day")
					return mkreal(secr / 86400.0);
			}
			if(dur >= 7 || dr.y != big 0 || dr.mo != big 0 || dr.w != big 0){
				if(dur == 7 && dr.y == big 0 &&
				   dr.mo == big 0 && dr.w == big 0)
					return mkreal(tdtotunits(dr,
						tdunitns(dunit)));
				rel4 := rel4x;
				if(rel4.tag == JsRead->VUNDEF)
					errthrow(E_RANGE, "relativeTo is required");
				if(rel4.tag == JsRead->VOBJ)
					tdchecktz(getprop(rel4, "timeZone"));
				st4 := tdrelparse(rel4);
				tdreldurcheck(dr);
				en4 := tdaddpdt(st4, dr, 1);
				daylen4 := big 86400000000000;
				if(dunit == "week" || dunit == "day"){
					# include the time part of the duration
					en5 := en4;
					base := big (daysfrom(en5.ty, en5.tm, en5.td) -
						daysfrom(st4.ty, st4.tm, st4.td)) * daylen4 +
						big ((en5.th * 3600 + en5.tmi * 60 + en5.ts) -
						   (st4.th * 3600 + st4.tmi * 60 + st4.ts)) * big 1000000000 +
						big ((en5.tms * 1000000 + en5.tus * 1000 + en5.tns) -
						   (st4.tms * 1000000 + st4.tus * 1000 + st4.tns));
					if(dunit == "day")
						return mkreal(real base / real daylen4);
					return mkreal(real base / real (big 7 * daylen4));
				}
				dd5 := tddiffdt(st4, en4, dunit, "nanosecond", 1, "trunc");
				drr := tdreaddur(dd5);
				whole := 0;
				if(dunit == "year")
					whole = int drr.y;
				else
					whole = int (drr.y * big 12 + drr.mo);
				mid4 := st4;
				r5 := ref Dur;
				if(dunit == "year")
					r5.y = big whole;
				else
					r5.mo = big whole;
				mid5 := tdaddpdt(st4, r5, 1);
				# remainder in ns from mid5 to en4
				rem4 := big (daysfrom(en4.ty, en4.tm, en4.td) -
					daysfrom(mid5.ty, mid5.tm, mid5.td)) * daylen4 +
					big ((en4.th * 3600 + en4.tmi * 60 + en4.ts) -
					   (mid5.th * 3600 + mid5.tmi * 60 + mid5.ts)) * big 1000000000 +
					big ((en4.tms * 1000000 + en4.tus * 1000 + en4.tns) -
					   (mid5.tms * 1000000 + mid5.tus * 1000 + mid5.tns));
				unitlen: big;
				ucal := tdcalv(mid5);
				uy0 := mid5.ty; um0 := mid5.tm; ud0 := mid5.td;
				if(tdcalreal(ucal) == 1)
					(uy0, um0, ud0) = tdi2c(ucal,
						uy0, um0, ud0);
				ycnt := 0;
				mcnt := 0;
				if(dunit == "year")
					ycnt = 1;
				else
					mcnt = 1;
				(ny5, nm5, nd5) := tdcaladdiso0(ucal,
					uy0, um0, ud0, ycnt, mcnt);
				unitlen = big (daysfrom(ny5, nm5, nd5) -
					daysfrom(mid5.ty, mid5.tm,
					mid5.td)) * daylen4;
				return mkreal(real whole + real rem4 / real unitlen);
			}
			return mkreal(tdtotunits(dr, tdunitns(dunit)));
		}
		if(id == N_TD_DUR_ADD || id == N_TD_DUR_SUB){
			tdbrand(recv, "Duration");
			ar := tdreaddur(recv);
			br := tdreaddur(argat(argv, 0));
			asg := 1;
			if(id == N_TD_DUR_SUB)
				asg = -1;
			return tdmkdur(tdadddur2(ar, br, asg));
		}
		if(id == N_TD_DUR_ROUND){
			tdbrand(recv, "Duration");
			r2 := tdreaddur(recv);
			ropts2 := argat(argv, 0);
			if(ropts2.tag == JsRead->VUNDEF)
				typethrow("options is required");
			ropts2 = tdroundarg(ropts2);
			tdroundopts(ropts2);
			# options are read in alphabetical order
			rlarg0 := tdnormunit(tdoptstr(ropts2, "largestUnit", ""));
			relv := mkundef();
			if(ropts2.tag == JsRead->VOBJ)
				relv = getprop(ropts2, "relativeTo");
			rinc := tdoptinc(ropts2);
			rmode := tdoptstr(ropts2, "roundingMode", "halfExpand");
			rsmall := tdnormunit(tdoptstr(ropts2, "smallestUnit", ""));
			if(rsmall == "" && rlarg0 == "")
				errthrow(E_RANGE, "smallestUnit or largestUnit required");
			if(rsmall == "")
				rsmall = "nanosecond";
			rsr := tdunitrank(rsmall);
			if(rsr == 0)
				errthrow(E_RANGE, "invalid smallestUnit");
			rl := rlarg0;
			if(rl == "")
				rl = "auto";
			if(rl == "auto"){
				if(r2.y != big 0) rl = "year";
				else if(r2.mo != big 0) rl = "month";
				else if(r2.w != big 0) rl = "week";
				else if(r2.d != big 0) rl = "day";
				else if(r2.h != big 0) rl = "hour";
				else if(r2.mi != big 0) rl = "minute";
				else if(r2.s != big 0) rl = "second";
				else if(r2.ms != big 0) rl = "millisecond";
				else if(r2.us != big 0) rl = "microsecond";
				else rl = "nanosecond";
				if(rsr > tdunitrank(rl)) rl = rsmall;
			}
			rlr := tdunitrank(rl);
			if(rlr == 0 || rsr > rlr)
				errthrow(E_RANGE, "invalid largestUnit");
			rinc = tdcheckinc(rinc, rsmall);
			if(relv.tag != JsRead->VUNDEF){
				if(relv.tag == JsRead->VOBJ)
					tdchecktz(getprop(relv, "timeZone"));
				if(!(relv.tag == JsRead->VOBJ &&
				   (relv.o.cls == TD_DATETIME ||
				    relv.o.cls == TD_ZDT ||
				    relv.o.cls == TD_PDATE)))
					tdrelparse(relv);
			}
			if(r2.y != big 0 || r2.mo != big 0 || r2.w != big 0 ||
			   rsr >= 8 || rlr >= 8){
				rel := relv;
				if(rel.tag == JsRead->VUNDEF)
					errthrow(E_RANGE, "relativeTo is required");
				if(rel.tag == JsRead->VOBJ)
					tdchecktz(getprop(rel, "timeZone"));
				start := tdrelparse(rel);
				tdreldurcheck(r2);
				end := tdaddpdt(start, r2, 1);
				end.tstr = start.tstr;
				return tddiffdt(start, end, rl, rsmall, rinc, rmode);
			}
			wtbig := 0;
			if(r2.y == big 0 && r2.mo == big 0 &&
			   r2.w == big 0 && rsr < 7 && rlr < 7 &&
			   rinc == 1 && rsmall == "nanosecond"){
				wt0 := tddurwide(r2);
				if(wt0.limbs[1] != big 0 ||
				   wt0.limbs[0] > big 9000000000000000000)
					wtbig = 1;
			}
			if(wtbig != 0){
				wt := tddurwide(r2);
				rw := ref Dur;
				rw.ovf = 1;
				rw.wn = wt;
				rw.rank = 7 - rlr;
				rw.y = big 0; rw.mo = big 0;
				rw.w = big 0; rw.d = big 0;
				return tdmkdur(rw);
			}
			rn := tddurns(r2);
			rn = tdroundto(rn, tdunitns(rsmall) * big rinc, rmode);
			return tdmkdur(tdmkdurns(rn, rlr, rsr));
		}
		if(id == N_TD_PDT_ROUND){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DATETIME)
				typethrow("not a PlainDateTime");
			prt := argat(argv, 0);
			if(prt.tag == JsRead->VUNDEF)
				typethrow("options is required");
			prt = tdroundarg(prt);
			tdroundopts(prt);
			prsmall := tdnormunit(tdoptstr(prt, "smallestUnit", ""));
			prr := tdunitrank(prsmall);
			if(prr == 0 || prr > 7)
				errthrow(E_RANGE, "invalid smallestUnit");
			pinc2 := tdoptinc(prt);
			pinc2 = tdcheckinc(pinc2, prsmall);
			pmode2 := tdoptstr(prt, "roundingMode", "halfExpand");
			daylen2 := big 86400000000000;
			ptot := big daysfrom(recv.o.ty, recv.o.tm, recv.o.td) * daylen2 +
				big (recv.o.th * 3600 + recv.o.tmi * 60 + recv.o.ts) *
				big 1000000000 +
				big (recv.o.tms * 1000000 + recv.o.tus * 1000 + recv.o.tns);
			ptot = tdroundtoap(ptot, tdunitns(prsmall) * big pinc2, pmode2);
			pfd := ptot / daylen2;
			prem := ptot - pfd * daylen2;
			if(prem < big 0){
				pfd--;
				prem = prem + daylen2;
			}
			(fy2, fm2, fd2) := civilfrom(int pfd);
			ph := int (prem / big 3600000000000);
			prem = prem - big ph * big 3600000000000;
			pmi := int (prem / big 60000000000);
			prem = prem - big pmi * big 60000000000;
			pse := int (prem / big 1000000000);
			pfr := int (prem - big pse * big 1000000000);
			o2 := tdnew(TD_DATETIME);
			o2.boxed = tdcalv(recv.o);
			o2.ty = fy2; o2.tm = fm2; o2.td = fd2;
			o2.th = ph; o2.tmi = pmi; o2.ts = pse;
			o2.tms = pfr / 1000000; o2.tus = pfr / 1000 % 1000;
			o2.tns = pfr % 1000;
			return mkobj(o2);
		}
		if(id == N_TD_PDT_WITHPT){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DATETIME)
				typethrow("not a PlainDateTime");
			ptv3 := argat(argv, 0);
			po3 := tdclone(recv.o);
			if(ptv3.tag != JsRead->VUNDEF){
				p3 := tdastime(ptv3);
				po3.th = p3.th; po3.tmi = p3.tmi; po3.ts = p3.ts;
				po3.tms = p3.tms; po3.tus = p3.tus; po3.tns = p3.tns;
			}else{
				po3.th = 0; po3.tmi = 0; po3.ts = 0;
				po3.tms = 0; po3.tus = 0; po3.tns = 0;
			}
			return mkobj(po3);
		}
		if(id == N_TD_ZDT_WITHPT){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_ZDT)
				typethrow("not a ZonedDateTime");
			ztv := argat(argv, 0);
			zth := 0; ztmi := 0; zts := 0; ztms := 0; ztus := 0; ztns := 0;
			if(ztv.tag != JsRead->VUNDEF){
				z3 := tdastime(ztv);
				zth = z3.th; ztmi = z3.tmi; zts = z3.ts;
				ztms = z3.tms; ztus = z3.tus; ztns = z3.tns;
			}
			(lsec3, lnsec3) := tdmkep(daysfrom(recv.o.ty,
				recv.o.tm, recv.o.td), zth, ztmi, zts,
				ztms, ztus, ztns, 0);
			(zsec3, zoff3) := tzutc(recv.o.tstr, lsec3);
			zns3 := lnsec3;
			tdvalidsec(zsec3);
			pzv := tdzdt_new(zsec3, zns3, recv.o.tstr);
			pzv.o.boxed = tdcalv(recv.o);
			return pzv;
		}
		if(id == N_TD_PDATE_TOZDT){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PDATE)
				typethrow("not a PlainDate");
			p1 := argat(argv, 0);
			ptz := "UTC";
			ptm: ref JsRead->Obj = nil;
			if(p1.tag == JsRead->VSTR)
				ptz = p1.s;
			else if(p1.tag == JsRead->VOBJ){
				tzv := getprop(p1, "timeZone");
				if(tdis(tzv, TD_ZDT))
					ptz = tzv.o.tstr;
				else if(tzv.tag == JsRead->VSTR)
					ptz = tzv.s;
				else
					typethrow("timeZone is required");
				ptv := getprop(p1, "plainTime");
				if(ptv.tag != JsRead->VUNDEF)
					ptm = tdastime(ptv);
			}else
				typethrow("invalid argument");
			if(ptm == nil)
				ptm = tdastime(mkstr("00:00:00"));
			(lsecp, lnsecp) := tdmkep(daysfrom(recv.o.ty,
				recv.o.tm, recv.o.td), ptm.th, ptm.tmi,
				ptm.ts, ptm.tms, ptm.tus, ptm.tns, 0);
			(psec, poff) := tzutc(ptz, lsecp);
			pnsec := lnsecp;
			tdvalidsec(psec);
			return tdzdt_new(psec, pnsec, ptz);
		}
		if(id == N_TD_PDT_TOZDT){
			tdobjopts(argat(argv, 1));
			tdoptstr(argat(argv, 1), "disambiguation", "compatible");
			tdoptstr(argat(argv, 1), "offset", "reject");
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DATETIME)
				typethrow("not a PlainDateTime");
			q1 := argat(argv, 0);
			qtz := "UTC";
			if(q1.tag == JsRead->VSTR)
				qtz = q1.s;
			else if(q1.tag == JsRead->VOBJ){
				tzv := getprop(q1, "timeZone");
				if(tdis(tzv, TD_ZDT))
					qtz = tzv.o.tstr;
				else if(tzv.tag == JsRead->VSTR)
					qtz = tzv.s;
				else
					typethrow("timeZone is required");
			}else
				typethrow("invalid argument");
			(lsecq, lnsecq) := tdmkep(daysfrom(recv.o.ty,
				recv.o.tm, recv.o.td), recv.o.th,
				recv.o.tmi, recv.o.ts, recv.o.tms,
				recv.o.tus, recv.o.tns, 0);
			(qsec, qoff) := tzutc(qtz, lsecq);
			qnsec := lnsecq;
			tdvalidsec(qsec);
			return tdzdt_new(qsec, qnsec, qtz);
		}
		if(id == N_TD_PDATE_ADD || id == N_TD_PDATE_SUB){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PDATE)
				typethrow("not a PlainDate");
			tdsetoverflow(argat(argv, 1));
			r := tdreaddur(argat(argv, 0));
			sg := 1;
			if(id == N_TD_PDATE_SUB)
				sg = -1;
			o := recv.o;
			cal := tdcalv(o);
			mpy := 12;
			if(tdcalreal(cal) == 1)
				mpy = tdcalmonths(cal);
			months := sg * int (r.y * big mpy + r.mo);
			ny: int;
			nm: int;
			nd: int;
			if(tdcalreal(cal) == 1){
				(cy, cm, cd) := tdi2c(cal, o.ty, o.tm, o.td);
				(cny, cnm, cnd) := tdcaladdup(cal, cy, cm, cd,
					sg * int r.y, sg * int r.mo);
				(ny, nm, nd) = tdc2i(cal, cny, cnm, cnd);
			}else{
				(ny, nm, nd) = tdaddmonths(o.ty, o.tm, o.td, months);
			}
			days := daysfrom(ny, nm, nd) + sg * int (r.w * big 7 + r.d);
			(fy, fm, fd) := civilfrom(days);
			if(!tdvalidiso(fy, fm, fd))
				errthrow(E_RANGE, "date out of range");
			av := tdmkdate(fy, fm, fd);
			av.o.boxed = cal;
			return av;
		}
		if(id == N_TD_PTIME_ADD || id == N_TD_PTIME_SUB){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PTIME)
				typethrow("not a PlainTime");
			r := tdreaddur(argat(argv, 0));
			sg := 1;
			if(id == N_TD_PTIME_SUB)
				sg = -1;
			o := recv.o;
			day := big 86400000000000;
			base := big (o.th * 3600 + o.tmi * 60 + o.ts) * big 1000000000 +
				big (o.tms * 1000000 + o.tus * 1000 + o.tns);
			delta := ((r.h * big 3600 + r.mi * big 60 + r.s) * big 1000000000 +
				(r.ms * big 1000000 + r.us * big 1000 + r.ns)) * big sg;
			t := base + delta;
			t = t % day;
			if(t < big 0)
				t += day;
			h := int (t / big 3600000000000);
			rem := t - big h * big 3600000000000;
			mi := int (rem / big 60000000000);
			rem = rem - big mi * big 60000000000;
			se := int (rem / big 1000000000);
			frac := int (rem - big se * big 1000000000);
			return tdmktime(h, mi, se, frac / 1000000, frac / 1000 % 1000, frac % 1000);
		}
		if(id == N_TD_PDATE_WITH){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PDATE)
				typethrow("not a PlainDate");
			x := argat(argv, 0);
			if(x.tag != JsRead->VOBJ || x.o.nkind == OK_SYMBOL)
				typethrow("with requires an object");
			o := recv.o;
			calw := tdcalv(o);
			if(x.o.cls >= TD_PDATE && x.o.cls <= TD_ZDT)
				typethrow("temporal object is not a property bag");
			cvf := getprop(x, "calendar");
			if(cvf.tag != JsRead->VUNDEF)
				typethrow("calendar is not allowed in with");
			tzf := getprop(x, "timeZone");
			if(tzf.tag != JsRead->VUNDEF)
				typethrow("timeZone is not allowed in with");
			if(calw == "iso8601"){
				(dvy, hdy) := tdbagpi(x, "day");
				(mov, hmo) := tdbagpi(x, "month");
				(mcx, hmc, mlp) := tdbagmc(x);
				(yv2, hy2) := tdbagpi(x, "year");
				if(hdy == 0 && hmo == 0 && hmc == 0 && hy2 == 0)
					typethrow("no fields provided");
				if(hdy != 0 && dvy < 1)
					errthrow(E_RANGE, "invalid day");
				if(hmo != 0 && mov < 1)
					errthrow(E_RANGE, "invalid month");
				tdobjopts(argat(argv, 1));
				ovf2 := tdoptstr(argat(argv, 1),
					"overflow", "constrain");
				tdreject = 0;
				if(ovf2 == "reject")
					tdreject = 1;
				fy := o.ty; fmo := o.tm; fd := o.td;
				if(hy2 != 0)
					fy = yv2;
				if(hmo != 0)
					fmo = mov;
				if(hmc != 0){
					if(hmo != 0 && mcx != mov)
						errthrow(E_RANGE,
						  "month and monthCode conflict");
					if(mcx < 1 || mcx > 12 ||
					   (mlp != 0 && mcx != 2))
						errthrow(E_RANGE,
						  "invalid monthCode");
					fmo = mcx;
				}
				if(hdy != 0)
					fd = dvy;
				if(hmo != 0 && fmo < 1)
					errthrow(E_RANGE, "invalid month");
				if(fd < 1)
					errthrow(E_RANGE, "invalid day");
				if(tdreject != 0 && (fmo > 12 ||
				   !tdvalid(fy, fmo, fd)))
					errthrow(E_RANGE, "invalid date");
				(cy2, cm2, cd2) := tdclampdate(fy, fmo, fd);
				if(!tdvalidpdt(cy2, cm2, cd2, 1, 0, 0,
				   0, 0, 0))
					errthrow(E_RANGE,
					 "date is outside the representable range");
				rr := tdnew(TD_PDATE);
				rr.ty = cy2; rr.tm = cm2; rr.td = cd2;
				return mkobj(rr);
			}
			tdsetoverflow(argat(argv, 1));
			y := o.ty; mo := o.tm; d := o.td;
			if(tdcalreal(calw) == 1)
				(y, mo, d) = tdi2c(calw, y, mo, d);
			else if(calw == "buddhist")
				y = y + 543;
			else if(calw == "roc")
				y = y - 1911;
			oy := y;
			oreg := mo;
			oisl := 0;
			if(calw == "hebrew" || calw == "chinese" ||
			   calw == "dangi")
				(oreg, oisl) = tchregof(calw, y, mo);
			yv := getprop(x, "year");
			if(yv.tag != JsRead->VUNDEF)
				y = tdint(yv);
			ewv := getprop(x, "era");
			eyw := getprop(x, "eraYear");
			if((ewv.tag != JsRead->VUNDEF) !=
			   (eyw.tag != JsRead->VUNDEF))
				typethrow("era and eraYear must be provided together");
			if((calw == "chinese" || calw == "dangi") &&
			   (ewv.tag != JsRead->VUNDEF ||
			    eyw.tag != JsRead->VUNDEF))
				typethrow("calendar does not support eras");
			if(ewv.tag == JsRead->VSTR && eyw.tag != JsRead->VUNDEF)
				y = tderatocal(ewv.s, tdint(eyw), calw);
			mv := getprop(x, "month");
			if(mv.tag != JsRead->VUNDEF)
				mo = tdint(mv);
			else if(tdmonthcode(x) > 0)
				mo = tdcodeof(calw, y, x);
			if(mv.tag != JsRead->VUNDEF && tdmonthcode(x) > 0 &&
			   tdcodeof(calw, y, x) != mo)
				errthrow(E_RANGE, "month and monthCode conflict");
			if(mv.tag == JsRead->VUNDEF && tdmonthcode(x) <= 0 &&
			   y != oy && (calw == "hebrew" ||
			   calw == "chinese" || calw == "dangi")){
				nm := tchnumof(calw, y, oreg, oisl);
				if(nm == 0){
					if(tdreject != 0)
						errthrow(E_RANGE,
						  "leap month does not exist");
					nm = tdmissmonth(calw, y, oreg);
				}
				mo = nm;
			}
			dv := getprop(x, "day");
			if(dv.tag != JsRead->VUNDEF)
				d = tdint(dv);
			if(tdcalreal(calw) == 1){
				mnc := tdcalmonthsy(calw, y);
				if(mo > mnc){
					if(tdreject != 0)
						errthrow(E_RANGE, "invalid date");
					mo = mnc;
				}
				dimc := tdcaldim(calw, y, mo);
				if(d > dimc){
					if(tdreject != 0)
						errthrow(E_RANGE, "invalid date");
					d = dimc;
				}
				(y, mo, d) = tdc2i(calw, y, mo, d);
			}else if(calw == "buddhist")
				y = y - 543;
			else if(calw == "roc")
				y = y + 1911;
			if(!tdvalid(y, mo, d)){
				if(tdreject != 0)
					errthrow(E_RANGE, "invalid ISO date");
				(y, mo, d) = tdclampdate(y, mo, d);
				if(!tdvalid(y, mo, d))
					errthrow(E_RANGE, "invalid ISO date");
			}
			wv := tdmkdate(y, mo, d);
			wv.o.boxed = tdcalv(o);
			return wv;
		}
		if(id == N_TD_PTIME_WITH){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PTIME)
				typethrow("not a PlainTime");
			tdsetoverflow(argat(argv, 1));
			x := argat(argv, 0);
			if(x.tag != JsRead->VOBJ || x.o.nkind == OK_SYMBOL)
				typethrow("with requires an object");
			o := recv.o;
			h := o.th; mi := o.tmi; se := o.ts; ms := o.tms; us := o.tus; ns := o.tns;
			hv := getprop(x, "hour"); if(hv.tag != JsRead->VUNDEF) h = tdint(hv);
			hv = getprop(x, "minute"); if(hv.tag != JsRead->VUNDEF) mi = tdint(hv);
			hv = getprop(x, "second"); if(hv.tag != JsRead->VUNDEF) se = tdint(hv);
			hv = getprop(x, "millisecond"); if(hv.tag != JsRead->VUNDEF) ms = tdint(hv);
			hv = getprop(x, "microsecond"); if(hv.tag != JsRead->VUNDEF) us = tdint(hv);
			hv = getprop(x, "nanosecond"); if(hv.tag != JsRead->VUNDEF) ns = tdint(hv);
			if(h < 0) h = 0; if(h > 23) h = 23;
			if(mi < 0) mi = 0; if(mi > 59) mi = 59;
			if(se < 0) se = 0; if(se > 59) se = 59;
			if(ms < 0) ms = 0; if(ms > 999) ms = 999;
			if(us < 0) us = 0; if(us > 999) us = 999;
			if(ns < 0) ns = 0; if(ns > 999) ns = 999;
			return tdmktime(h, mi, se, ms, us, ns);
		}
		if(id == N_TD_PDATE_UNTIL || id == N_TD_PDATE_SINCE){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PDATE)
				typethrow("not a PlainDate");
			b := tdasdate(argat(argv, 0));
			opts := argat(argv, 1);
			tdobjopts(opts);
			largest := tdnormunit(tdoptstr(opts, "largestUnit", "auto"));
			if(largest == "")
				largest = "auto";
			a := recv.o;
			qsmallest := tdnormunit(tdoptstr(opts, "smallestUnit", "day"));
			largest = tdautolargest(largest, qsmallest, "day");
			qlr := tdunitrank(largest);
			qsr := tdunitrank(qsmallest);
			if(qlr < 7 || qlr > 10 || qsr < 7 || qsr > 10 || qsr > qlr)
				errthrow(E_RANGE, "invalid unit");
			qinc2 := tdoptinc(opts);
			qmode2 := tdoptstr(opts, "roundingMode", "trunc");
			if(id == N_TD_PDATE_SINCE)
				qmode2 = tdnegmode(qmode2);
			rv: JsRead->V;
			if(qsr >= 8 || (qsr == 7 && qinc2 > 1))
				rv = tdrounddate(a, b, largest, qsmallest,
					qinc2, qmode2);
			else
				rv = tddate_until(a, b, largest);
			if(id == N_TD_PDATE_SINCE)
				rv = tdnegv(rv);
			return rv;
		}
		if(id == N_TD_PTIME_UNTIL || id == N_TD_PTIME_SINCE){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PTIME)
				typethrow("not a PlainTime");
			qb := tdastime(argat(argv, 0));
			qopts := argat(argv, 1);
			tdobjopts(qopts);
			qsmall := tdnormunit(tdoptstr(qopts, "smallestUnit", "nanosecond"));
			qlargest := tdnormunit(tdoptstr(qopts, "largestUnit", "auto"));
			qlargest = tdautolargest(qlargest, qsmall, "hour");
			qinc := tdoptinc(qopts);
			qmode := tdoptstr(qopts, "roundingMode", "trunc");
			if(id == N_TD_PTIME_SINCE)
				qmode = tdnegmode(qmode);
			wlr := tdunitrank(qlargest);
			wsr := tdunitrank(qsmall);
			if(wlr == 0 || wsr == 0 || wsr > wlr || wlr > 6)
				errthrow(E_RANGE, "invalid unit");
			wa := big (recv.o.th * 3600 + recv.o.tmi * 60 +
				recv.o.ts) * big 1000000000 +
				big (recv.o.tms * 1000000 + recv.o.tus * 1000 +
				recv.o.tns);
			wb := big (qb.th * 3600 + qb.tmi * 60 + qb.ts) *
				big 1000000000 +
				big (qb.tms * 1000000 + qb.tus * 1000 +
				qb.tns);
			wtot := wb - wa;
			wtot = tdroundto(wtot, tdunitns(qsmall) * big qinc, qmode);
			wr := tdmkdurns(wtot, wlr, wsr);
			dvv := tdmkdur(wr);
			if(id == N_TD_PTIME_SINCE)
				dvv = tdnegv(dvv);
			return dvv;
		}
		if(id == N_TD_DUR_NEGATED || id == N_TD_DUR_ABS){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DURATION)
				typethrow("not a Duration");
			r := tdreaddur(recv);
			if(id == N_TD_DUR_NEGATED){
				r.y = -r.y; r.mo = -r.mo; r.w = -r.w; r.d = -r.d;
				r.h = -r.h; r.mi = -r.mi; r.s = -r.s;
				r.ms = -r.ms; r.us = -r.us; r.ns = -r.ns;
			}else{
				if(r.y < big 0) r.y = -r.y;
				if(r.mo < big 0) r.mo = -r.mo;
				if(r.w < big 0) r.w = -r.w;
				if(r.d < big 0) r.d = -r.d;
				if(r.h < big 0) r.h = -r.h;
				if(r.mi < big 0) r.mi = -r.mi;
				if(r.s < big 0) r.s = -r.s;
				if(r.ms < big 0) r.ms = -r.ms;
				if(r.us < big 0) r.us = -r.us;
				if(r.ns < big 0) r.ns = -r.ns;
			}
			return tdmkdur(r);
		}
		if(id == N_TD_DUR_WITH){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_DURATION)
				typethrow("not a Duration");
			x := argat(argv, 0);
			if(x.tag != JsRead->VOBJ || x.o.nkind == OK_SYMBOL ||
			   x.o.nkind == OK_LIST)
				typethrow("with requires an object");
			r := tdreaddur(recv);
			if(x.tag == JsRead->VOBJ){
				# fields are read in alphabetical order
				hv := getprop(x, "days"); if(hv.tag != JsRead->VUNDEF) r.d = tdintbig(hv);
				hv = getprop(x, "hours"); if(hv.tag != JsRead->VUNDEF) r.h = tdintbig(hv);
				hv = getprop(x, "microseconds"); if(hv.tag != JsRead->VUNDEF) r.us = tdintbig(hv);
				hv = getprop(x, "milliseconds"); if(hv.tag != JsRead->VUNDEF) r.ms = tdintbig(hv);
				hv = getprop(x, "minutes"); if(hv.tag != JsRead->VUNDEF) r.mi = tdintbig(hv);
				hv = getprop(x, "months"); if(hv.tag != JsRead->VUNDEF) r.mo = tdfieldbig(hv, 4294967296.0);
				hv = getprop(x, "nanoseconds"); if(hv.tag != JsRead->VUNDEF) r.ns = tdintbig(hv);
				hv = getprop(x, "seconds"); if(hv.tag != JsRead->VUNDEF) r.s = tdintbig(hv);
				hv = getprop(x, "weeks"); if(hv.tag != JsRead->VUNDEF) r.w = tdfieldbig(hv, 4294967296.0);
				hv = getprop(x, "years"); if(hv.tag != JsRead->VUNDEF) r.y = tdfieldbig(hv, 4294967296.0);
			}
			tdchkdur(r);
			return tdmkdur(r);
		}
		if(id == N_TD_EQUALS){
			a := tdbrand(recv, "Temporal type");
			x := argat(argv, 0);
			b: ref JsRead->Obj;
			if(a.cls == TD_PDATE)
				b = tdasdate(x);
			else if(a.cls == TD_PTIME)
				b = tdastime(x);
			else if(a.cls == TD_ZDT)
				b = tdaszdt(x, a.tstr);
			else if(a.cls == TD_PYM)
				b = tdaspym2(x);
			else if(a.cls == TD_PMD)
				b = tdapmd2(x);
			else if(a.cls == TD_DATETIME)
				b = tdaspdt(x);
			else if(a.cls == TD_DURATION){
				if(x.tag != JsRead->VOBJ && x.tag != JsRead->VSTR)
					typethrow("cannot convert to Duration");
				db := tdreaddur(x);
				da := tdreaddur(recv);
				return mkbool(da.y == db.y && da.mo == db.mo &&
					da.w == db.w && da.d == db.d && da.h == db.h &&
					da.mi == db.mi && da.s == db.s && da.ms == db.ms &&
					da.us == db.us && da.ns == db.ns);
			}else if(a.cls == TD_INSTANT){
				if(tdis(x, TD_INSTANT))
					b = x.o;
				else{
					(esec, ensec) := tdasinstantv(x);
					b = tdnew(TD_INSTANT);
					b.tsec = esec; b.tnsec = ensec;
				}
			}else
				return mkbool(0);
			if(a.cls != TD_PTIME && a.cls != TD_INSTANT &&
			   a.cls != TD_DURATION &&
			   tdcalcanon(tdcalv(a)) != tdcalcanon(tdcalv(b)))
				return mkbool(0);
			if(a.cls == TD_PDATE)
				return mkbool(a.ty == b.ty && a.tm == b.tm && a.td == b.td);
			if(a.cls == TD_PTIME)
				return mkbool(a.th == b.th && a.tmi == b.tmi && a.ts == b.ts &&
					a.tms == b.tms && a.tus == b.tus && a.tns == b.tns);
			if(a.cls == TD_ZDT)
				return mkbool(a.tsec == b.tsec && a.tnsec == b.tnsec &&
					tzeq(a.tstr, b.tstr));
			if(a.cls == TD_PYM)
				return mkbool(a.ty == b.ty && a.tm == b.tm);
			if(a.cls == TD_PMD)
				return mkbool(a.tm == b.tm && a.td == b.td);
			if(a.cls == TD_DATETIME)
				return mkbool(a.ty == b.ty && a.tm == b.tm && a.td == b.td &&
					a.th == b.th && a.tmi == b.tmi && a.ts == b.ts &&
					a.tms == b.tms && a.tus == b.tus && a.tns == b.tns);
			if(a.cls == TD_INSTANT)
				return mkbool(a.tsec == b.tsec &&
					a.tnsec == b.tnsec);
			if(a.cls == TD_DURATION)
				return mkbool(a.ty == b.ty && a.tm == b.tm && a.td == b.td &&
					a.th == b.th && a.tmi == b.tmi && a.ts == b.ts &&
					a.tms == b.tms && a.tus == b.tus && a.tns == b.tns &&
					a.tsec == b.tsec && a.tnsec == b.tnsec);
			return mkbool(0);
		}
		if(id == N_TD_TOSTRING || id == N_TD_TOJSON){
			o := tdbrand(recv, "Temporal type");
			opts := argat(argv, 0);
			if((opts.tag != JsRead->VUNDEF && opts.tag != JsRead->VOBJ &&
			   opts.tag != JsRead->VFUNC && opts.tag != VNATIVE) ||
			   (opts.tag == JsRead->VOBJ && opts.o.nkind == OK_SYMBOL))
				typethrow("options must be an object");
			if(o.cls == TD_DURATION){
				dfdig := 0;
				dhasf := 0;
				dsmall := "";
				dmode := "trunc";
				if(opts.tag == JsRead->VOBJ){
					fv := getprop(opts,
						"fractionalSecondDigits");
					(dhasf, dfdig) = tdoptfdigits(fv);
					rv := getprop(opts, "roundingMode");
					if(rv.tag != JsRead->VUNDEF){
						rs := strval(toprim(curg,
							currr, rv,
							"string"));
						if(rs != "ceil" &&
						   rs != "floor" &&
						   rs != "trunc" &&
						   rs != "expand" &&
						   rs != "halfExpand" &&
						   rs != "halfCeil" &&
						   rs != "halfFloor" &&
						   rs != "halfTrunc" &&
						   rs != "halfEven")
							errthrow(E_RANGE,
							  "invalid roundingMode");
						dmode = rs;
					}
					sv := getprop(opts, "smallestUnit");
					if(sv.tag != JsRead->VUNDEF){
						ss := strval(toprim(curg,
							currr, sv,
							"string"));
						dsmall = tdnormunit(ss);
					}
				}
				if(o.tstr != "" && o.tstr[0] == 'o')
					return mkstr(tddurstr(o));
				return mkstr(tddurstr3(o, dfdig, dhasf,
					dsmall, dmode));
			}
			cann := "auto";
			fdigits := 0;
			hasf := 0;
			small := "";
			rmode := "trunc";
			offs := "auto";
			tzname := "auto";
			izone := "UTC";
			izonegiven := 0;
			if(opts.tag == JsRead->VOBJ){
				if(o.cls == TD_PDATE || o.cls == TD_PYM ||
				   o.cls == TD_PMD || o.cls == TD_DATETIME ||
				   o.cls == TD_ZDT){
					cv := getprop(opts, "calendarName");
					if(cv.tag != JsRead->VUNDEF){
						cs := strval(toprim(curg, currr,
							cv, "string"));
						if(cs != "auto" && cs != "always" &&
						   cs != "never" && cs != "critical")
							errthrow(E_RANGE,
								"invalid calendarName");
						cann = cs;
					}
				}
				if(o.cls != TD_PDATE && o.cls != TD_PYM &&
				   o.cls != TD_PMD){
					fv := getprop(opts,
						"fractionalSecondDigits");
					(hasf, fdigits) = tdoptfdigits(fv);
					if(o.cls == TD_ZDT){
						ov := getprop(opts, "offset");
						if(ov.tag != JsRead->VUNDEF){
							osv := strval(
							  toprim(curg,
							  currr, ov,
							  "string"));
							if(osv != "auto" &&
							   osv != "never")
								errthrow(
								  E_RANGE,
								  "invalid offset option");
							offs = osv;
						}
					}
					rv := getprop(opts, "roundingMode");
					if(rv.tag != JsRead->VUNDEF){
						rs := strval(toprim(curg,
							currr, rv,
							"string"));
						if(rs != "ceil" &&
						   rs != "floor" &&
						   rs != "trunc" &&
						   rs != "expand" &&
						   rs != "halfExpand" &&
						   rs != "halfCeil" &&
						   rs != "halfFloor" &&
						   rs != "halfTrunc" &&
						   rs != "halfEven")
							errthrow(E_RANGE,
							  "invalid roundingMode");
						rmode = rs;
					}
					sv := getprop(opts, "smallestUnit");
					if(sv.tag != JsRead->VUNDEF){
						ss := strval(toprim(curg,
							currr, sv,
							"string"));
						small = tdnormunit(ss);
					}
					if(o.cls == TD_ZDT){
						tnv := getprop(opts,
							"timeZoneName");
						if(tnv.tag != JsRead->VUNDEF){
							tsv := strval(
							  toprim(curg,
							  currr, tnv,
							  "string"));
							if(tsv != "auto" &&
							   tsv != "never" &&
							   tsv != "critical")
								errthrow(
								  E_RANGE,
								  "invalid timeZoneName");
							tzname = tsv;
						}
					}
					if(o.cls == TD_INSTANT){
						tzv := getprop(opts,
							"timeZone");
						if(tzv.tag != JsRead->VUNDEF){
							izone = tdzoneopt(tzv);
							izonegiven = 1;
						}
					}
				}
			}
			caln := tdcalv(o);
			suffix := "";
			if(cann == "always")
				suffix = "[u-ca=" + caln + "]";
			else if(cann == "critical")
				suffix = "[!u-ca=" + caln + "]";
			else if(cann == "auto"){
				if(caln != "iso8601")
					suffix = "[u-ca=" + caln + "]";
			}else if(cann != "never")
				errthrow(E_RANGE, "invalid calendarName");
			showcal := suffix != "";
			ro := o;
			rsec: big;
			rnsec: int;
			if((small != "" || hasf) && o.cls != TD_PDATE &&
			   o.cls != TD_PYM && o.cls != TD_PMD){
				unit: big;
				if(small != ""){
					sr2 := tdunitrank(small);
					if(sr2 == 0 || sr2 > 5)
						errthrow(E_RANGE, "invalid smallestUnit");
					unit = tdunitns(small);
					if(small == "minute"){
						fdigits = -2;
						hasf = 0;
					}else if(small == "second"){
						fdigits = 0; hasf = 1;
					}else if(small == "millisecond"){
						fdigits = 3; hasf = 1;
					}else if(small == "microsecond"){
						fdigits = 6; hasf = 1;
					}else if(small == "nanosecond"){
						fdigits = 9; hasf = 1;
					}else
						errthrow(E_RANGE,
							"invalid smallestUnit");
				}else{
					unit = big 1;
					for(fk := 0; fk < 9 - fdigits; fk++)
						unit = unit * big 10;
				}
				if(o.cls == TD_PTIME){
					daylen2 := big 86400000000000;
					tot2 := big (o.th * 3600 + o.tmi * 60 + o.ts) *
						big 1000000000 +
						big (o.tms * 1000000 + o.tus * 1000 + o.tns);
					tot2 = tdroundto(tot2, unit, rmode) % daylen2;
					if(tot2 < big 0)
						tot2 = tot2 + daylen2;
					ro = tdclone(o);
					ro.ty = 0; ro.tm = 1; ro.td = 1;
					ro.th = int (tot2 / big 3600000000000);
					tot2 = tot2 - big ro.th * big 3600000000000;
					ro.tmi = int (tot2 / big 60000000000);
					tot2 = tot2 - big ro.tmi * big 60000000000;
					ro.ts = int (tot2 / big 1000000000);
					rf2 := int (tot2 - big ro.ts * big 1000000000);
					ro.tms = rf2 / 1000000;
					ro.tus = rf2 / 1000 % 1000;
					ro.tns = rf2 % 1000;
				}else if(o.cls == TD_DATETIME){
					daylen2 := big 86400000000000;
					tot2 := big (o.th * 3600 + o.tmi * 60 + o.ts) *
						big 1000000000 +
						big (o.tms * 1000000 + o.tus * 1000 + o.tns);
					tot2 = tdroundto(tot2, unit, rmode);
					fd2 := big daysfrom(o.ty, o.tm, o.td);
					if(tot2 >= daylen2){
						tot2 = tot2 - daylen2;
						fd2 = fd2 + big 1;
					}
					ro = tdclone(o);
					(fy2, fm2, fd3) :=
						civilfrom(int fd2);
					if(!tdvalidiso(fy2, fm2, fd3))
						errthrow(E_RANGE,
							"datetime out of range");
					if(tot2 == big 0 && fy2 == -271821 &&
					   fm2 == 4 && fd3 == 19)
						errthrow(E_RANGE,
							"datetime out of range");
					ro.ty = fy2; ro.tm = fm2;
					ro.td = fd3;
					ro.th = int (tot2 / big 3600000000000);
					tot2 = tot2 - big ro.th * big 3600000000000;
					ro.tmi = int (tot2 / big 60000000000);
					tot2 = tot2 - big ro.tmi * big 60000000000;
					ro.ts = int (tot2 / big 1000000000);
					rf2 := int (tot2 - big ro.ts * big 1000000000);
					ro.tms = rf2 / 1000000;
					ro.tus = rf2 / 1000 % 1000;
					ro.tns = rf2 % 1000;
				}else if(o.cls == TD_ZDT || o.cls == TD_INSTANT){
					if(unit >= big 1000000000){
						rsec = tdroundsecs(o.tsec, o.tnsec,
							unit / big 1000000000, rmode);
						rnsec = 0;
					}else{
						rnsec = int tdroundto(big o.tnsec, unit, rmode);
						rsec = o.tsec;
						if(rnsec >= 1000000000){
							rsec = rsec + big 1;
							rnsec = rnsec - 1000000000;
						}
					}
					if(o.cls == TD_ZDT)
						ro = tdzdt_new(rsec, rnsec, o.tstr).o;
					else{
						ro = tdnew(TD_INSTANT);
						ro.tsec = rsec; ro.tnsec = rnsec;
					}
				}
			}
			if(o.cls == TD_PDATE)
				return mkstr(tdfmtdate(o.ty, o.tm, o.td) + suffix);
			if(o.cls == TD_DATETIME)
				return mkstr(tdtimedate2(ro, fdigits, hasf) + suffix);
			if(o.cls == TD_PTIME)
				return mkstr(tdtimestr2(ro, fdigits, hasf));
			if(o.cls == TD_DURATION)
				return mkstr(tddurstr(o));
			if(o.cls == TD_INSTANT)
				return mkstr(tdinstant_str3(ro.tsec, ro.tnsec,
					fdigits, hasf, izone, izonegiven));
			if(o.cls == TD_PYM){
				out2 := tdyearstr(o.ty) + "-" + tdpad(o.tm, 2);
				if(showcal)
					out2 += "-" + tdpad(o.td, 2);
				return mkstr(out2 + suffix);
			}
			if(o.cls == TD_PMD){
				outp := tdpad(o.tm, 2) + "-" + tdpad(o.td, 2);
				if(showcal)
					outp = tdyearstr(o.ty) + "-" + outp;
				return mkstr(outp + suffix);
			}
			if(o.cls == TD_ZDT){
				out := tdtimedate2(ro, fdigits, hasf);
				if(offs != "never")
					out += tzoffstr(tzoffsetat(o.tstr,
						ro.tsec));
				if(tzname != "never"){
					zc := o.tstr;
					if(zc == "")
						zc = "UTC";
					out += "[";
					if(tzname == "critical")
						out += "!";
					out += zc + "]";
				}
				return mkstr(out + suffix);
			}
			return mkundef();
		}
		if(id == N_TD_TOLOCALE){
			o := tdbrand(recv, "Temporal type");
			lopts := argat(argv, 1);
			if(lopts.tag == JsRead->VOBJ){
				ds := getprop(lopts, "dateStyle");
				ts := getprop(lopts, "timeStyle");
				if(ds.tag != JsRead->VUNDEF || ts.tag != JsRead->VUNDEF){
					conf := array[] of {"weekday", "era", "year",
						"month", "day", "hour", "minute", "second",
						"dayPeriod", "fractionalSecondDigits"};
					for(ci := 0; ci < len conf; ci++)
						if(getprop(lopts, conf[ci]).tag !=
						   JsRead->VUNDEF)
							typethrow("conflicting options");
				}
			}
			if(o.cls == TD_DURATION)
				return mkstr(tddurstr(o));
			la := argat(argv, 0);
			lb := argat(argv, 1);
			da := array[2] of JsRead->V;
			da[0] = la; da[1] = lb;
			dv := constructv(g, rr, mknative(N_DTF_CTOR),
				mkundef(), da);
			if(dv.tag != JsRead->VOBJ || dv.o.nkind != OK_PLAIN)
				typethrow("DateTimeFormat constructor failed");
			return mkstr(intlformatdate(dv.o, recv));
		}
		if(id == N_TD_VALUEOF)
			typethrow("valueOf is not supported on Temporal types");
		if(id == N_TD_COMPARE){
			a := argat(argv, 0);
			b := argat(argv, 1);
			tc := -1;
			if(recv.tag == VNATIVE && recv.b == N_TD_ZDT_CTOR){
				za := tdaszdt(a, "UTC");
				zb := tdaszdt(b, "UTC");
				return mkint(tdepcmp(mkobj(za), mkobj(zb)));
			}
			if((recv.tag == VNATIVE && recv.b == N_TD_DURATION_CTOR) ||
			   (a.tag == JsRead->VOBJ && a.o.cls == TD_DURATION)){
				da := tdreaddur(a);
				db := tdreaddur(b);
				if(argv != nil && len argv >= 3)
					tdobjopts(argv[2]);
				na: big;
				nb: big;
				rel := mkundef();
				if(len argv >= 3){
					o3 := argv[2];
					if(o3.tag == JsRead->VOBJ ||
					   o3.tag == JsRead->VFUNC ||
					   o3.tag == VNATIVE)
						rel = getprop(o3, "relativeTo");
					else if(o3.tag != JsRead->VUNDEF)
						rel = o3;
				}
				cal := da.y != big 0 || da.mo != big 0 || da.w != big 0 ||
					db.y != big 0 || db.mo != big 0 || db.w != big 0;
				if(rel.tag != JsRead->VUNDEF){
					if(rel.tag == JsRead->VOBJ)
						tdchecktz(getprop(rel, "timeZone"));
					# force validation even when not needed
					if((rel.tag == JsRead->VSTR ||
					    rel.tag == JsRead->VOBJ) &&
					   !(rel.tag == JsRead->VOBJ &&
					    (rel.o.cls == TD_DATETIME ||
					     rel.o.cls == TD_ZDT ||
					     rel.o.cls == TD_PDATE)))
						tdrelparse(rel);
				}
				if(!cal){
					if(da.ovf != 0 && da.wn != nil){
						if(db.ovf == 0 || db.wn == nil)
							return mkint(1);
						return mkint(wbcmp(da.wn, db.wn));
					}
					if(db.ovf != 0 && db.wn != nil)
						return mkint(-1);
					na = tddurns(da);
					nb = tddurns(db);
				}else{
					if(rel.tag == JsRead->VUNDEF){
						if(da.y == db.y && da.mo == db.mo &&
						   da.w == db.w && da.d == db.d &&
						   da.h == db.h && da.mi == db.mi &&
						   da.s == db.s && da.ms == db.ms &&
						   da.us == db.us && da.ns == db.ns)
							return mkint(0);
						errthrow(E_RANGE, "relativeTo is required");
					}
					st := tdrelparse(rel);
					tdreldurcheck(da);
					tdreldurcheck(db);
					ea := tdaddpdt(st, da, 1);
					eb := tdaddpdt(st, db, 1);
					if(!tdvalidpdt(ea.ty, ea.tm, ea.td, ea.th,
					   ea.tmi, ea.ts, ea.tms, ea.tus, ea.tns) ||
					   !tdvalidpdt(eb.ty, eb.tm, eb.td, eb.th,
					   eb.tmi, eb.ts, eb.tms, eb.tus, eb.tns))
						errthrow(E_RANGE,
						  "relativeTo target is out of range");
					dda := daysfrom(ea.ty, ea.tm, ea.td) -
						daysfrom(st.ty, st.tm, st.td);
					ddb := daysfrom(eb.ty, eb.tm, eb.td) -
						daysfrom(st.ty, st.tm, st.td);
					if(big dda >= big 4294967296 ||
					   big dda <= -big 4294967296 ||
					   big ddb >= big 4294967296 ||
					   big ddb <= -big 4294967296)
						errthrow(E_RANGE,
						  "date duration is out of range");
					daylen3 := big 86400000000000;
					na = big (daysfrom(ea.ty, ea.tm, ea.td) - daysfrom(st.ty, st.tm, st.td)) * daylen3 +
						big ((ea.th * 3600 + ea.tmi * 60 + ea.ts) - (st.th * 3600 + st.tmi * 60 + st.ts)) * big 1000000000 +
						big ((ea.tms * 1000000 + ea.tus * 1000 + ea.tns) - (st.tms * 1000000 + st.tus * 1000 + st.tns));
					nb = big (daysfrom(eb.ty, eb.tm, eb.td) - daysfrom(st.ty, st.tm, st.td)) * daylen3 +
						big ((eb.th * 3600 + eb.tmi * 60 + eb.ts) - (st.th * 3600 + st.tmi * 60 + st.ts)) * big 1000000000 +
						big ((eb.tms * 1000000 + eb.tus * 1000 + eb.tns) - (st.tms * 1000000 + st.tus * 1000 + st.tns));
				}
				if(na < nb) return mkint(-1);
				if(na > nb) return mkint(1);
				return mkint(0);
			}
			if(recv.tag == VNATIVE){
				if(recv.b == N_TD_PDATE_CTOR) tc = TD_PDATE;
				else if(recv.b == N_TD_PTIME_CTOR) tc = TD_PTIME;
				else if(recv.b == N_TD_PDT_CTOR) tc = TD_DATETIME;
				else if(recv.b == N_TD_PYM_CTOR) tc = TD_PYM;
				else if(recv.b == N_TD_PMD_CTOR) tc = TD_PMD;
				else if(recv.b == N_TD_INSTANT_CTOR) tc = TD_INSTANT;
			}
			oa: ref JsRead->Obj;
			ob: ref JsRead->Obj;
			if(tc == TD_PDATE){
				oa = tdasdate(a);
				ob = tdasdate(b);
			}else if(tc == TD_PTIME){
				oa = tdastime(a);
				ob = tdastime(b);
			}else if(tc == TD_DATETIME){
				oa = tdaspdt(a);
				ob = tdaspdt(b);
			}else if(tc == TD_PYM){
				oa = tdaspym2(a);
				ob = tdaspym2(b);
			}else if(tc == TD_PMD){
				oa = tdapmd2(a);
				ob = tdapmd2(b);
			}else if(tc == TD_INSTANT){
				oa = ref JsRead->Obj;
				ob = ref JsRead->Obj;
				if(tdis(a, TD_INSTANT))
					oa = tdnew(TD_INSTANT);
				else
					oa = tdnew(TD_INSTANT);
				asec: big;
				ansec: int;
				(asec, ansec) = tdasinstantv(a);
				oa.tsec = asec;
				oa.tnsec = ansec;
				oa.tstr = "UTC";
				if(tdis(b, TD_INSTANT)){
					ob = b.o;
				}else{
					(bsec2, bnsec2) := tdasinstantv(b);
					ob = tdnew(TD_INSTANT);
					ob.tsec = bsec2;
					ob.tnsec = bnsec2;
					ob.tstr = "UTC";
				}
				return mkint(tdepcmp(mkobj(oa), mkobj(ob)));
			}else
				typethrow("arguments are not the same Temporal type");
			if(tc == TD_PDATE){
				da := daysfrom(oa.ty, oa.tm, oa.td);
				db := daysfrom(ob.ty, ob.tm, ob.td);
				if(da < db) return mkint(-1);
				if(da > db) return mkint(1);
				return mkint(0);
			}
			if(tc == TD_PTIME){
				ta := (oa.th * 3600 + oa.tmi * 60 + oa.ts) * 1000000000 +
					oa.tms * 1000000 + oa.tus * 1000 + oa.tns;
				tb := (ob.th * 3600 + ob.tmi * 60 + ob.ts) * 1000000000 +
					ob.tms * 1000000 + ob.tus * 1000 + ob.tns;
				if(ta < tb) return mkint(-1);
				if(ta > tb) return mkint(1);
				return mkint(0);
			}
			if(tc == TD_DATETIME){
				ka := (daysfrom(oa.ty, oa.tm, oa.td) * 86400 +
					oa.th * 3600 + oa.tmi * 60 + oa.ts) * 1000 + oa.tms;
				kb := (daysfrom(ob.ty, ob.tm, ob.td) * 86400 +
					ob.th * 3600 + ob.tmi * 60 + ob.ts) * 1000 + ob.tms;
				if(ka < kb) return mkint(-1);
				if(ka > kb) return mkint(1);
				return mkint(0);
			}
			if(tc == TD_PYM){
				ka := oa.ty * 12 + oa.tm;
				kb := ob.ty * 12 + ob.tm;
				if(ka < kb) return mkint(-1);
				if(ka > kb) return mkint(1);
				return mkint(0);
			}
			if(tc == TD_PMD){
				da := oa.tm * 31 + oa.td;
				db := ob.tm * 31 + ob.td;
				if(da < db) return mkint(-1);
				if(da > db) return mkint(1);
				return mkint(0);
			}
			a = mkobj(oa);
			b = mkobj(ob);
			if(a.tag != JsRead->VOBJ || b.tag != JsRead->VOBJ ||
			   a.o.cls != b.o.cls)
				typethrow("arguments are not the same Temporal type");
			if(a.o.cls == TD_PDATE){
				da := daysfrom(a.o.ty, a.o.tm, a.o.td);
				db := daysfrom(b.o.ty, b.o.tm, b.o.td);
				if(da < db) return mkint(-1);
				if(da > db) return mkint(1);
				return mkint(0);
			}
			if(a.o.cls == TD_ZDT)
				return mkint(tdepcmp(a, b));
			if(a.o.cls == TD_PYM){
				ka := a.o.ty * 12 + a.o.tm;
				kb := b.o.ty * 12 + b.o.tm;
				if(ka < kb) return mkint(-1);
				if(ka > kb) return mkint(1);
				return mkint(0);
			}
			if(a.o.cls == TD_PMD){
				ka := a.o.tm * 100 + a.o.td;
				kb := b.o.tm * 100 + b.o.td;
				if(ka < kb) return mkint(-1);
				if(ka > kb) return mkint(1);
				return mkint(0);
			}
			if(a.o.cls == TD_DATETIME){
				ka := big daysfrom(a.o.ty, a.o.tm, a.o.td) * big 86400 +
					big ((a.o.th * 60 + a.o.tmi) * 60 + a.o.ts);
				kb := big daysfrom(b.o.ty, b.o.tm, b.o.td) * big 86400 +
					big ((b.o.th * 60 + b.o.tmi) * 60 + b.o.ts);
				ta := big (a.o.tms * 1000000 + a.o.tus * 1000 + a.o.tns);
				tb := big (b.o.tms * 1000000 + b.o.tus * 1000 + b.o.tns);
				if(ka + ta < kb + tb) return mkint(-1);
				if(ka + ta > kb + tb) return mkint(1);
				return mkint(0);
			}
			if(a.o.cls == TD_PTIME){
				ka := ((a.o.th * 60 + a.o.tmi) * 60 + a.o.ts) * 1000000000 +
					a.o.tms * 1000000 + a.o.tus * 1000 + a.o.tns;
				kb := ((b.o.th * 60 + b.o.tmi) * 60 + b.o.ts) * 1000000000 +
					b.o.tms * 1000000 + b.o.tus * 1000 + b.o.tns;
				if(ka < kb) return mkint(-1);
				if(ka > kb) return mkint(1);
				return mkint(0);
			}
			if(a.o.cls == TD_INSTANT)
				return mkint(tdepcmp(a, b));
			return mkint(0);
		}
		if(id == N_TD_GETISOFIELDS){
			if(recv.tag != JsRead->VOBJ)
				typethrow("not a Temporal type");
			o := recv.o;
			iso := ref JsRead->Obj;
			iso.nkind = OK_PLAIN;
			setplain(iso, "calendar", mkstr("iso8601"));
			if(o.cls == TD_DATETIME){
				setplain(iso, "isoYear", mkint(o.ty));
				setplain(iso, "isoMonth", mkint(o.tm));
				setplain(iso, "isoDay", mkint(o.td));
				setplain(iso, "isoHour", mkint(o.th));
				setplain(iso, "isoMinute", mkint(o.tmi));
				setplain(iso, "isoSecond", mkint(o.ts));
				setplain(iso, "isoMillisecond", mkint(o.tms));
				setplain(iso, "isoMicrosecond", mkint(o.tus));
				setplain(iso, "isoNanosecond", mkint(o.tns));
			}else if(o.cls == TD_PDATE || o.cls == TD_PTIME){
				if(o.cls == TD_PDATE){
					setplain(iso, "isoYear", mkint(o.ty));
					setplain(iso, "isoMonth", mkint(o.tm));
					setplain(iso, "isoDay", mkint(o.td));
				}else{
					setplain(iso, "isoHour", mkint(o.th));
					setplain(iso, "isoMinute", mkint(o.tmi));
					setplain(iso, "isoSecond", mkint(o.ts));
					setplain(iso, "isoMillisecond", mkint(o.tms));
					setplain(iso, "isoMicrosecond", mkint(o.tus));
					setplain(iso, "isoNanosecond", mkint(o.tns));
				}
			}
			return mkobj(iso);
		}
		if(id == N_TD_PDATE_TOPDT){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PDATE)
				typethrow("not a PlainDate");
			o := recv.o;
			tv := argat(argv, 0);
			r := tdnew(TD_DATETIME);
			r.boxed = tdcalv(o);
			r.ty = o.ty; r.tm = o.tm; r.td = o.td;
			if(tv.tag != JsRead->VUNDEF){
				tobj := tdastime(tv);
				r.th = tobj.th; r.tmi = tobj.tmi; r.ts = tobj.ts;
				r.tms = tobj.tms; r.tus = tobj.tus; r.tns = tobj.tns;
			}
			return mkobj(r);
		}
		if(id == N_TD_PDATE_TOPYM){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PDATE)
				typethrow("not a PlainDate");
			o := tdnew(TD_PYM);
			o.boxed = tdcalv(recv.o);
			o.ty = recv.o.ty; o.tm = recv.o.tm; o.td = 1;
			return mkobj(o);
		}
		if(id == N_TD_PDATE_TOPMD){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_PDATE)
				typethrow("not a PlainDate");
			o := tdnew(TD_PMD);
			o.boxed = tdcalv(recv.o);
			o.ty = recv.o.ty; o.tm = recv.o.tm; o.td = recv.o.td;
			return mkobj(o);
		}
		if(id == N_TD_ZDT_STARTOFDAY){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_ZDT)
				typethrow("not a ZonedDateTime");
			o := recv.o;
			lsec := big daysfrom(o.ty, o.tm, o.td) * big 86400;
			(esec, eoff) := tzutc(o.tstr, lsec);
			r := tdzdt_new(esec, 0, o.tstr);
			r.o.boxed = tdcalv(o);
			return r;
		}
		if(id == N_TD_PTIME_TOPDT){
			o := recv.o;
			dv := argat(argv, 0);
			dobj := tdasdate(dv);
			r := tdnew(TD_DATETIME);
			r.ty = dobj.ty; r.tm = dobj.tm; r.td = dobj.td;
			r.th = o.th; r.tmi = o.tmi; r.ts = o.ts;
			r.tms = o.tms; r.tus = o.tus; r.tns = o.tns;
			return mkobj(r);
		}
		if(id == N_TD_INST_FROMMS){
			mv := numval(toprim(curg, currr, argat(argv, 0), "number"));
			if(isnanx(mv) || isinfx(mv))
				errthrow(E_RANGE, "invalid epoch milliseconds");
			if(mt != nil && mv != mt->floor(mv))
				errthrow(E_RANGE,
					"epoch milliseconds must be an integer");
			secx := mv / 1000.0;
			seci := tdtrunc(secx);
			nsecx := tdtrunc((secx - real seci) * 1000000.0);
			if(nsecx < 0){
				nsecx = nsecx + 1000000;
				seci = seci - 1;
			}
			secb := big seci;
			tdvalidsec(secb);
			o := tdnew(TD_INSTANT);
			o.tsec = secb; o.tnsec = nsecx * 1000;
			o.tstr = "UTC";
			return mkobj(o);
		}
		if(id == N_TD_INST_FROMNS){
			x := tdtobig(argat(argv, 0));
			(secb, nsecb) := v2ep(x);
			tdvalidsec(secb);
			o := tdnew(TD_INSTANT);
			o.tsec = secb; o.tnsec = nsecb;
			o.tstr = "UTC";
			return mkobj(o);
		}
		if(id == N_TD_INST_TOZDTISO){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_INSTANT)
				typethrow("not an Instant");
			tv := argat(argv, 0);
			tz := "UTC";
			if(tv.tag != JsRead->VUNDEF)
				tz = tdtzid(tv);
			return tdzdt_new(recv.o.tsec, recv.o.tnsec, tz);
		}
		if(id == N_TD_ZDT_GETTZTRANS){
			if(recv.tag != JsRead->VOBJ || recv.o.cls != TD_ZDT)
				typethrow("not a ZonedDateTime");
			dv := argat(argv, 0);
			if(dv.tag != JsRead->VSTR)
				tdobjopts(dv);
			ds := "";
			if(dv.tag == JsRead->VOBJ){
				dv2 := getprop(dv, "direction");
				if(dv2.tag != JsRead->VUNDEF)
					ds = strval(toprim(curg, currr, dv2, "string"));
			}else if(dv.tag == JsRead->VSTR)
				ds = dv.s;
			if(ds != "next" && ds != "previous")
				errthrow(E_RANGE, "invalid direction");
			return mknull();
		}
		if(id == N_TD_NOW_INSTANT){
			o := tdnew(TD_INSTANT);
			(nsec0, nns0) := (big 0, 0);
			(nsec0, nns0) = tdbig2ep(big (int nowms()) * big 1000000);
			o.tsec = nsec0; o.tnsec = nns0;
			o.tstr = "UTC";
			return mkobj(o);
		}
		if(id == N_TD_NOW_PDATE){
			if(argv != nil && len argv >= 1 &&
			   argv[0].tag != JsRead->VUNDEF)
				tdtzid(argv[0]);
			(y, mo, d, h, mi, se, mm, wd) := dateparts(nowms());
			return tdmkdate(y, mo, d);
		}
		if(id == N_TD_NOW_PTIME){
			if(argv != nil && len argv >= 1 &&
			   argv[0].tag != JsRead->VUNDEF)
				tdtzid(argv[0]);
			(y, mo, d, h, mi, se, mm, wd) := dateparts(nowms());
			return tdmktime(h, mi, se, mm, 0, 0);
		}
		if(id == N_TD_NOW_PDT){
			if(argv != nil && len argv >= 1 &&
			   argv[0].tag != JsRead->VUNDEF)
				tdtzid(argv[0]);
			(y, mo, d, h, mi, se, mm, wd) := dateparts(nowms());
			o := tdnew(TD_DATETIME);
			o.ty = y; o.tm = mo; o.td = d;
			o.th = h; o.tmi = mi; o.ts = se;
			o.tms = mm; o.tus = 0; o.tns = 0;
			return mkobj(o);
		}
		if(id == N_TD_NOW_ZDT){
			z := "UTC";
			if(argv != nil && len argv >= 1 &&
			   argv[0].tag != JsRead->VUNDEF)
				z = tdtzid(argv[0]);
			(nsec1, nns1) := tdbig2ep(big (int nowms()) * big 1000000);
			return tdzdt_new(nsec1, nns1, z);
		}
		if(id == N_TD_NOW_TZID)
			return mkstr("UTC");
		return mkundef();
	}
	if((id >= N_INTL_GETCANON && id <= N_LOCALE_GETWEEK) ||
	   id == N_NF_RANGE || id == N_NF_RANGEPARTS ||
	   id == N_PLURAL_SELECTRANGE || id == N_SEG_CONTAINING){
		if(id == N_INTL_GETCANON){
			ls := intlcanonlist(argat(argv, 0));
			return mkobj(ls);
		}
		if(id == N_INTL_SUPPORTEDVALUESOF){
			key := strval(argat(argv, 0));
			no := newlist();
			if(key == "calendar"){
				listpush(no, mkstr("gregory"));
				listpush(no, mkstr("iso8601"));
			}else if(key == "collation"){
				listpush(no, mkstr("emoji"));
				listpush(no, mkstr("eor"));
			}else if(key == "currency"){
				listpush(no, mkstr("USD"));
				listpush(no, mkstr("EUR"));
				listpush(no, mkstr("JPY"));
				listpush(no, mkstr("GBP"));
			}else if(key == "numberingSystem"){
				listpush(no, mkstr("latn"));
				listpush(no, mkstr("arab"));
			}else if(key == "timeZone"){
				return mkobj(tzzonelist());
			}else if(key == "unit"){
				listpush(no, mkstr("meter"));
				listpush(no, mkstr("second"));
				listpush(no, mkstr("byte"));
			}else
				errthrow(E_RANGE, "invalid key");
			return mkobj(no);
		}
		if(id == N_DTF_CTOR) return intlnew(IN_DTF, argv);
		if(id == N_NF_CTOR) return intlnew(IN_NF, argv);
		if(id == N_COLL_CTOR) return intlnew(IN_COLL, argv);
		if(id == N_PLURAL_CTOR) return intlnew(IN_PLURAL, argv);
		if(id == N_LIST_CTOR) return intlnew(IN_LIST, argv);
		if(id == N_RTF_CTOR) return intlnew(IN_RTF, argv);
		if(id == N_SEG_CTOR) return intlnew(IN_SEG, argv);
		if(id == N_DISP_CTOR) return intlnew(IN_DISP, argv);
		if(id == N_DUR_CTOR) return intlnew(IN_DUR, argv);
		if(id == N_LOCALE_CTOR){
			v := argat(argv, 0);
			if(v.tag != JsRead->VSTR && v.tag != JsRead->VOBJ)
				typethrow("locale tag required");
			tag := v.s;
			if(v.tag == JsRead->VOBJ){
				if(tdis(v, TD_NONE))
					tag = "";
				else
					tag = v.o.tstr;
			}
			(t, ok) := intlcanon(tag);
			if(!ok)
				errthrow(E_RANGE, "invalid language tag");
			o := ref JsRead->Obj;
			o.nkind = OK_PLAIN;
			o.cls = IN_LOCALE;
			o.tstr = t;
			if(argv != nil && len argv >= 2 && argv[1].tag == JsRead->VOBJ)
				o.pval = argv[1];
			o.proto = intlpro[intlproidx(IN_LOCALE)];
			return mkobj(o);
		}
		if((id >= N_DTF_RESOLVED && id <= N_LOCALE_GETWEEK) ||
		   id == N_NF_RANGE || id == N_NF_RANGEPARTS ||
		   id == N_PLURAL_SELECTRANGE || id == N_SEG_CONTAINING){
			cls := IN_DTF;
			if(id >= N_NF_RESOLVED && id <= N_NF_SUPPORTED) cls = IN_NF;
			else if(id >= N_PLURAL_CTOR && id <= N_PLURAL_SUPPORTED) cls = IN_PLURAL;
			else if(id >= N_COLL_CTOR && id <= N_COLL_SUPPORTED) cls = IN_COLL;
			else if(id >= N_LIST_CTOR && id <= N_LIST_SUPPORTED) cls = IN_LIST;
			else if(id >= N_RTF_CTOR && id <= N_RTF_SUPPORTED) cls = IN_RTF;
			else if(id >= N_SEG_CTOR && id <= N_SEG_SUPPORTED) cls = IN_SEG;
			else if(id >= N_DISP_CTOR && id <= N_DISP_SUPPORTED) cls = IN_DISP;
			else if(id >= N_DUR_CTOR && id <= N_DUR_SUPPORTED) cls = IN_DUR;
			if(id == N_DTF_RESOLVED) return intlresolved(intlthis(recv, IN_DTF));
			if(id == N_NF_RESOLVED) return intlresolved(intlthis(recv, IN_NF));
			if(id == N_COLL_RESOLVED) return intlresolved(intlthis(recv, IN_COLL));
			if(id == N_PLURAL_RESOLVED) return intlresolved(intlthis(recv, IN_PLURAL));
			if(id == N_LIST_RESOLVED) return intlresolved(intlthis(recv, IN_LIST));
			if(id == N_RTF_RESOLVED) return intlresolved(intlthis(recv, IN_RTF));
			if(id == N_SEG_RESOLVED) return intlresolved(intlthis(recv, IN_SEG));
			if(id == N_DISP_RESOLVED) return intlresolved(intlthis(recv, IN_DISP));
			if(id == N_DUR_RESOLVED) return intlresolved(intlthis(recv, IN_DUR));
			if(id == N_DTF_SUPPORTED || id == N_NF_SUPPORTED ||
			   id == N_COLL_SUPPORTED || id == N_PLURAL_SUPPORTED ||
			   id == N_LIST_SUPPORTED || id == N_RTF_SUPPORTED ||
			   id == N_SEG_SUPPORTED || id == N_DISP_SUPPORTED ||
			   id == N_DUR_SUPPORTED)
				return mkobj(intlcanonlist(argat(argv, 0)));
			if(id == N_DTF_GETFORMAT){
				intlthis(recv, IN_DTF);
				return bindfn(mknative(N_DTF_FORMAT), recv);
			}
			if(id == N_NF_GETFORMAT){
				intlthis(recv, IN_NF);
				return bindfn(mknative(N_NF_FORMAT), recv);
			}
			if(id == N_DTF_FORMAT)
				return mkstr(intlformatdate(intlthis(recv, IN_DTF), argat(argv, 0)));
			if(id == N_NF_FORMAT)
				return intlpartsnum(intlthis(recv, IN_NF), argat(argv, 0));
			if(id == N_DTF_PARTS){
				o := intlthis(recv, IN_DTF);
				return intlpartsdate(o, argat(argv, 0));
			}
			if(id == N_NF_PARTS){
				o := intlthis(recv, IN_NF);
				s := strval(intlpartsnum(o, argat(argv, 0)));
				no := newlist();
				start := 0;
				for(i := 0; i <= len s; i++){
					if(i == len s || s[i] == '.'){
						if(i > start)
							intlpushpart(no, "integer", s[start:i]);
						if(i < len s)
							intlpushpart(no, "decimal", ".");
						start = i + 1;
					}
				}
				return mkobj(no);
			}
			if(id == N_DTF_RANGE || id == N_DTF_RANGEPARTS){
				o := intlthis(recv, IN_DTF);
				a := intlformatdate(o, argat(argv, 0));
				b := intlformatdate(o, argat(argv, 1));
				if(id == N_DTF_RANGE)
					return mkstr(a + " – " + b);
				no := newlist();
				intlpushpart(no, "startRange", a);
				intlpushpart(no, "shared", " – ");
				intlpushpart(no, "endRange", b);
				return mkobj(no);
			}
			if(id == N_NF_RANGE || id == N_NF_RANGEPARTS){
				o := intlthis(recv, IN_NF);
				av := argat(argv, 0);
				bv := argat(argv, 1);
				if(av.tag == JsRead->VUNDEF ||
				   bv.tag == JsRead->VUNDEF)
					typethrow("undefined argument");
				xa := numval(toprim(g, rr, av, "number"));
				xb := numval(toprim(g, rr, bv, "number"));
				if(isnanx(xa) || isnanx(xb))
					errthrow(E_RANGE, "NaN argument");
				sa := strval(intlpartsnum(o, av));
				sb := strval(intlpartsnum(o, bv));
				if(id == N_NF_RANGE)
					return mkstr(sa + " – " + sb);
				no := newlist();
				intlpushpart(no, "startRange", sa);
				intlpushpart(no, "shared", " – ");
				intlpushpart(no, "endRange", sb);
				return mkobj(no);
			}
			if(id == N_PLURAL_SELECTRANGE){
				o := intlthis(recv, IN_PLURAL);
				av := argat(argv, 0);
				bv := argat(argv, 1);
				if(av.tag == JsRead->VUNDEF ||
				   bv.tag == JsRead->VUNDEF)
					typethrow("undefined argument");
				x := numval(toprim(g, rr, av, "number"));
				y := numval(toprim(g, rr, bv, "number"));
				if(isnanx(x) || isnanx(y))
					errthrow(E_RANGE, "NaN argument");
				typ := intlstr(o, "type", "cardinal");
				if(x == y){
					if(typ == "ordinal"){
						if(x == 1.0) return mkstr("one");
						if(x == 2.0) return mkstr("two");
						if(x == 3.0) return mkstr("few");
						return mkstr("other");
					}
					if(x == 1.0) return mkstr("one");
					return mkstr("other");
				}
				return mkstr("other");
			}
			if(id == N_PLURAL_SELECT){
				o := intlthis(recv, IN_PLURAL);
				x := numval(toprim(g, rr, argat(argv, 0), "number"));
				typ := intlstr(o, "type", "cardinal");
				if(typ == "ordinal"){
					if(x == 1.0) return mkstr("one");
					if(x == 2.0) return mkstr("two");
					if(x == 3.0) return mkstr("few");
					return mkstr("other");
				}
				if(x == 1.0) return mkstr("one");
				return mkstr("other");
			}
			if(id == N_COLL_COMPARE){
				intlthis(recv, IN_COLL);
				c := strcmp2(strval(argat(argv, 0)), strval(argat(argv, 1)));
				return mkint(c);
			}
			if(id == N_LIST_FORMAT)
				return mkstr(intlformatlist(intlthis(recv, IN_LIST), argat(argv, 0)));
			if(id == N_LIST_PARTS){
				o := intlthis(recv, IN_LIST);
				s := intlformatlist(o, argat(argv, 0));
				no := newlist();
				intlpushpart(no, "element", s);
				return mkobj(no);
			}
			if(id == N_RTF_FORMAT || id == N_RTF_PARTS){
				o := intlthis(recv, IN_RTF);
				n := tdtrunc(numval(toprim(g, rr, argat(argv, 0), "number")));
				unit := strval(argat(argv, 1));
				auto := intlstr(o, "numeric", "always") == "auto";
				s := "";
				if(auto && unit == "day" && n == 0) s = "today";
				else if(auto && unit == "day" && n == -1) s = "yesterday";
				else if(auto && unit == "day" && n == 1) s = "tomorrow";
				else{
					un := unit;
					av := n;
					if(av < 0) av = -av;
					if(av != 1)
						un += "s";
					if(n < 0)
						s = sys->sprint("%d %s ago", -n, un);
					else
						s = sys->sprint("in %d %s", n, un);
				}
				if(id == N_RTF_FORMAT)
					return mkstr(s);
				no := newlist();
				intlpushpart(no, "literal", s);
				return mkobj(no);
			}
			if(id == N_SEG_SEGMENT){
				o := intlthis(recv, IN_SEG);
				txt := strval(argat(argv, 0));
				no := newlist();
				for(i := 0; i < len txt; i++){
					p := ref JsRead->Obj;
					p.nkind = OK_PLAIN;
					setplain(p, "segment", mkstr(txt[i:i+1]));
					setplain(p, "index", mkint(i));
					setplain(p, "input", mkstr(txt));
					listpush(no, mkobj(p));
				}
				setplain(no, "@@seginput", mkstr(txt));
				setplain(no, "containing",
					mkn(N_SEG_CONTAINING, "containing"));
				pfset(no, "containing", P_NONENUM, 1);
				return mkobj(no);
			}
			if(id == N_SEG_CONTAINING){
				if(recv.tag != JsRead->VOBJ ||
				   recv.o.nkind != OK_LIST ||
				   !hasplain(recv.o, "@@seginput"))
					typethrow("not a Segments object");
				iv := argat(argv, 0);
				if(iv.tag == JsRead->VBIG)
					typethrow("cannot convert a BigInt to a number");
				n := int numval(toprim(g, rr, iv, "number"));
				inp := strval(getplain(recv.o, "@@seginput"));
				if(n < 0 || n >= len inp)
					return mkundef();
				for(i := 0; i < recv.o.nelem; i++){
					e := recv.o.elems[i];
					if(e.tag != JsRead->VOBJ)
						continue;
					idx := int numval(getprop(e, "index"));
					sg2 := strval(getprop(e, "segment"));
					if(n >= idx && n < idx + len sg2)
						return e;
				}
				return mkundef();
			}
			if(id == N_DISP_OF){
				intlthis(recv, IN_DISP);
				return mkstr(strval(argat(argv, 0)));
			}
			if(id == N_DUR_FORMAT)
				return mkstr(intldurationstr(intlthis(recv, IN_DUR), argat(argv, 0)));
			if(id == N_DUR_PARTS){
				s := intldurationstr(intlthis(recv, IN_DUR), argat(argv, 0));
				no := newlist();
				intlpushpart(no, "literal", s);
				return mkobj(no);
			}
			if(id == N_LOCALE_TOSTRING)
				return mkstr(intlthis(recv, IN_LOCALE).tstr);
			if(id == N_LOCALE_MAX || id == N_LOCALE_MIN){
				o := intlthis(recv, IN_LOCALE);
				n := ref JsRead->Obj;
				n.nkind = OK_PLAIN;
				n.cls = IN_LOCALE;
				n.tstr = o.tstr;
				n.proto = intlpro[intlproidx(IN_LOCALE)];
				return mkobj(n);
			}
			if(id >= N_LOCALE_GETCAL && id <= N_LOCALE_GETWEEK){
				intlthis(recv, IN_LOCALE);
				if(id == N_LOCALE_GETTEXT){
					ti := ref JsRead->Obj;
					ti.nkind = OK_PLAIN;
					setplain(ti, "direction", mkstr("ltr"));
					return mkobj(ti);
				}
				if(id == N_LOCALE_GETWEEK){
					wi := ref JsRead->Obj;
					wi.nkind = OK_PLAIN;
					setplain(wi, "firstDay", mkint(7));
					we := newlist();
					listpush(we, mkint(6));
					listpush(we, mkint(7));
					setplain(wi, "weekend", mkobj(we));
					setplain(wi, "minimalDays", mkint(1));
					return mkobj(wi);
				}
				no := newlist();
				if(id == N_LOCALE_GETCAL)
					listpush(no, mkstr("gregory"));
				else if(id == N_LOCALE_GETCOLL)
					listpush(no, mkstr("emoji"));
				else if(id == N_LOCALE_GETHOUR)
					listpush(no, mkstr("h12"));
				else if(id == N_LOCALE_GETNUM)
					listpush(no, mkstr("latn"));
				else
					listpush(no, mkstr("UTC"));
				return mkobj(no);
			}
		}
	}
	if(id >= N_REG_D1 && id <= N_REG_RIGHT){
		if(recv.tag != VNATIVE || recv.b != N_REGEX_CTOR)
			typethrow("not the RegExp constructor");
		if(id == N_REG_INPUT)
			return mkstr(rxinput);
		if(id == N_REG_LAST)
			return mkstr(rxlast);
		if(id == N_REG_LPAREN)
			return mkstr(rxlastparen);
		if(id == N_REG_LEFT)
			return mkstr(rxleft);
		if(id == N_REG_RIGHT)
			return mkstr(rxright);
		return mkstr("");
	}
	if(id == N_SAB_CTOR){
		n := int numval(toprim(g, rr, argat(argv, 0), "number"));
		if(n < 0)
			n = 0;
		if(n > 67108864)
			errthrow(E_RANGE, "invalid SharedArrayBuffer length");
		max7 := n;
		gro7 := 0;
		if(argv != nil && len argv >= 2 &&
		   argv[1].tag == JsRead->VOBJ){
			mv7 := getprop(argv[1], "maxByteLength");
			if(mv7.tag != JsRead->VUNDEF){
				max7 = int numval(toprim(g, rr, mv7,
					"number"));
				if(max7 < n || max7 > 67108864)
					errthrow(E_RANGE,
						"invalid maxByteLength");
				gro7 = 1;
			}
		}
		o := ref JsRead->Obj;
		o.nkind = OK_ABUF;
		o.off = n;
		o.nelem = max7;
		o.refkind = gro7;
		o.tstr = "shared";
		return mkobj(o);
	}
	if(id == N_SAB_GROW){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ABUF ||
		   recv.o.tstr != "shared")
			typethrow("not a SharedArrayBuffer");
		so7 := recv.o;
		if(so7.refkind == 0)
			typethrow("SharedArrayBuffer is not growable");
		n7 := toindex(argat(argv, 0), 0);
		if(n7 > so7.nelem)
			errthrow(E_RANGE, "invalid length");
		so7.off = n7;
		return mkundef();
	}
	if(id == N_SAB_MAXLEN){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ABUF ||
		   recv.o.tstr != "shared")
			typethrow("not a SharedArrayBuffer");
		return mkint(recv.o.nelem);
	}
	if(id == N_SAB_GROWABLE){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ABUF ||
		   recv.o.tstr != "shared")
			typethrow("not a SharedArrayBuffer");
		return mkbool(recv.o.refkind != 0);
	}
	if(id == N_SAB_TAG){
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_ABUF &&
		   recv.o.tstr == "shared")
			return mkstr("SharedArrayBuffer");
		return mkundef();
	}
	if(id == N_SAB_SLICE){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ABUF ||
		   recv.o.tstr != "shared")
			typethrow("not a SharedArrayBuffer");
		lo := tointarg(argat(argv, 0), 0);
		hi := recv.o.off;
		if(argv != nil && len argv >= 2)
			hi = tointarg(argv[1], hi);
		if(lo < 0) lo = 0;
		if(hi > recv.o.off) hi = recv.o.off;
		if(hi < lo) hi = lo;
		o := ref JsRead->Obj;
		o.nkind = OK_ABUF;
		o.off = hi - lo;
		o.tstr = "shared";
		return mkobj(o);
	}
	if(id >= N_ATOMICS_ADD && id <= N_ATOMICS_PAUSE){
		if(id == N_ATOMICS_PAUSE)
			return mkundef();
		if(id == N_ATOMICS_ISLOCKFREE){
			n := int numval(toprim(g, rr, argat(argv, 0), "number"));
			return mkbool(n == 1 || n == 2 || n == 4 || n == 8);
		}
		tv: JsRead->V;
		base := 0;
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST &&
		   recv.o.takind != 0)
			tv = recv;
		else{
			tv = argat(argv, 0);
			base = 1;
		}
		if(tv.tag != JsRead->VOBJ || tv.o.nkind != OK_LIST ||
		   tv.o.takind == 0)
			typethrow("not a typed array");
		o := tv.o;
		k := o.takind;
		if(k == TA_FLOAT32 || k == TA_FLOAT64 || k == TA_BIGINT64 ||
		   k == TA_BIGUINT64)
			typethrow("not an integer typed array");
		i := int numval(toprim(g, rr, argat(argv, base), "number"));
		if(i < 0 || i >= o.nelem)
			errthrow(E_RANGE, "index out of range");
		bb := tahasbuf(o);
		cur := o.elems[i];
		if(bb != nil)
			cur = tadec1(bb, o.off + i * tabytes(k), k);
		if(id == N_ATOMICS_LOAD)
			return cur;
		if(id == N_ATOMICS_STORE){
			v := tacoerce(k, argat(argv, base+1));
			o.elems[i] = v;
			if(bb != nil)
				taenc1(bb, o.off + i * tabytes(k), k, v);
			return v;
		}
		if(id == N_ATOMICS_WAIT){
			expected := tacoerce(k, argat(argv, base+1));
			if(veq(cur, expected))
				return mkstr("timed-out");
			return mkstr("not-equal");
		}
		if(id == N_ATOMICS_NOTIFY)
			return mkint(0);
		if(id == N_ATOMICS_WAITASYNC){
			expected := tacoerce(k, argat(argv, base+1));
			res := ref JsRead->Obj;
			res.nkind = OK_PLAIN;
			if(!veq(cur, expected)){
				setplain(res, "async", mkbool(0));
				setplain(res, "value", mkstr("not-equal"));
				return mkobj(res);
			}
			if(argv != nil && len argv > base+2){
				setplain(res, "async", mkbool(0));
				setplain(res, "value", mkstr("timed-out"));
				return mkobj(res);
			}
			setplain(res, "async", mkbool(1));
			setplain(res, "value", newpromise());
			return mkobj(res);
		}
		old := cur;
		if(id == N_ATOMICS_CMPXCHG){
			exp := tacoerce(k, argat(argv, base+1));
			if(veq(old, exp)){
				nv := tacoerce(k, argat(argv, base+2));
				o.elems[i] = nv;
				if(bb != nil)
					taenc1(bb, o.off + i * tabytes(k),
						k, nv);
			}
			return old;
		}
		v := tacoerce(k, argat(argv, base+1));
		x := int numval(old);
		y := int numval(v);
		if(id == N_ATOMICS_ADD)
			x = x + y;
		else if(id == N_ATOMICS_SUB)
			x = x - y;
		else if(id == N_ATOMICS_AND)
			x = x & y;
		else if(id == N_ATOMICS_OR)
			x = x | y;
		else if(id == N_ATOMICS_XOR)
			x = x ^ y;
		else
			x = y;
		nv2 := tacoerce(k, mkint(x));
		o.elems[i] = nv2;
		if(bb != nil)
			taenc1(bb, o.off + i * tabytes(k), k, nv2);
		return old;
	}
	if(id == N_BIGINT_CTOR){
		x := argat(argv, 0);
		if(x.tag == JsRead->VREAL){
			z := x.r;
			if(isnanx(z) || isinfx(z) ||
			   (mt != nil && z != mt->floor(z)))
				errthrow(E_RANGE, "The number " + strval(x) + " cannot be converted to a BigInt");
			return mkbig(strbig(sys->sprint("%.0f", z)));
		}
		if(x.tag == JsRead->VBIG)
			return x;
		if(x.tag == JsRead->VSTR)
			return strbigv(x.s);
		if(x.tag == JsRead->VINT || x.tag == JsRead->VBOOL)
			return mkbig(tobig(x));
		typethrow("Cannot convert to BigInt");
	}
	if(id == N_BIGINT_ASINT || id == N_BIGINT_ASUINT){
		bits := int numval(toprim(g, rr, argat(argv, 0), "number"));
		x := tobig(argat(argv, 1));
		if(bits <= 0 || bits > 64)
			return mkbig(big 0);
		if(id == N_BIGINT_ASINT){
			m := big 1 << bits;
			x = x % m;
			if(x < big 0)
				x = x + m;
			if(x >= (big 1 << (bits - 1)))
				x = x - m;
			return mkbig(x);
		}
		m := big 1 << bits;
		x = x % m;
		if(x < big 0)
			x = x + m;
		return mkbig(x);
	}
	if(id == N_PROXY_CTOR || id == N_PROXY_REVOCABLE){
		if(id == N_PROXY_CTOR && !constructing)
			typethrow("Constructor Proxy requires 'new'");
		tv := argat(argv, 0);
		hv := argat(argv, 1);
		if((tv.tag != JsRead->VOBJ && tv.tag != JsRead->VFUNC &&
		    tv.tag != VNATIVE) || hv.tag != JsRead->VOBJ ||
		   (tv.tag == JsRead->VOBJ && tv.o.nkind == OK_SYMBOL) ||
		   hv.o.nkind == OK_SYMBOL)
			typethrow("Cannot create proxy with a non-object");
		po := ref JsRead->Obj;
		po.nkind = OK_PROXY;
		po.pval = tv;
		po.gfn = hv;
		po.refkind = 0;
		if(id == N_PROXY_CTOR)
			return mkobj(po);
		rev := ref JsRead->Obj;
		rev.nkind = OK_ACCESSOR;
		ro := ref JsRead->Obj;
		ro.nkind = OK_PLAIN;
		setplain(ro, "proxy", mkobj(po));
		rvf := bindfn(mknative(N_PROXY_REVOKE), mkobj(po));
		if(rvf.tag == JsRead->VOBJ)
			rvf.o.tstr = "revoke";
		setplain(ro, "revoke", rvf);
		return mkobj(ro);
	}
	if(id == N_PROXY_REVOKE){
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind == OK_PROXY)
			recv.o.refkind = 1;
		return mkundef();
	}
	if(id == N_IN_OP)
		return mkbool(hasprop(argat(argv, 1), strval(argat(argv, 0)), 0));
	if(id == N_OBJ_HASOWN){
		ov := argat(argv, 0);
		kn := propekey(argat(argv, 1));
		if(ov.tag == JsRead->VFUNC){
			if(kn == "length" || kn == "name" || kn == "prototype")
				return mkbool(1);
			if(getfprop(ov.f, kn).tag != JsRead->VUNDEF)
				return mkbool(1);
			return mkbool(0);
		}
		if(ov.tag == JsRead->VSTR){
			if(kn == "length")
				return mkbool(1);
			i := arrayname(kn);
			return mkbool(i >= 0 && i < len ov.s);
		}
		if(ov.tag == JsRead->VOBJ){
			if(ov.o.nkind == OK_LIST){
				if(kn == "length")
					return mkbool(1);
				i := arrayname(kn);
				return mkbool(i >= 0 && i < ov.o.nelem);
			}
			return mkbool(getplain(ov.o, kn).tag != JsRead->VUNDEF);
		}
		return mkbool(0);
	}
	if(id == N_OBJ_ISPROTO){
		av := argat(argv, 0);
		if(av.tag != JsRead->VOBJ)
			return mkbool(0);
		if(recv.tag != JsRead->VOBJ)
			return mkbool(0);
		if(recv.o == arrproto)
			return mkbool(av.o.nkind == OK_LIST);
		if(recv.o == objproto)
			return mkbool(1);
		return mkbool(0);
	}
	if(id == N_OBJ_DEFGETTER || id == N_OBJ_DEFSETTER){
		key := propekey(argat(argv, 0));
		fv := argat(argv, 1);
		if(fv.tag != JsRead->VFUNC && fv.tag != VNATIVE &&
		   !(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_BOUND))
			typethrow("getter/setter must be a function");
		dsc := ref JsRead->Obj;
		dsc.nkind = OK_PLAIN;
		if(id == N_OBJ_DEFGETTER)
			setplain(dsc, "get", fv);
		else
			setplain(dsc, "set", fv);
		setplain(dsc, "enumerable", mkbool(1));
		setplain(dsc, "configurable", mkbool(1));
		if(recv.tag == JsRead->VOBJ){
			defpropobj(recv.o, key, dsc);
			return mkundef();
		}
		typethrow("not an object");
	}
	if(id == N_OBJ_LOOKGETTER || id == N_OBJ_LOOKSETTER){
		if(recv.tag != JsRead->VOBJ)
			return mkundef();
		key := propekey(argat(argv, 0));
		q := recv.o;
		for(d := 0; d < 32 && q != nil; d++){
			for(i := 0; i < q.nprop; i++)
				if(q.props[i].name == key){
					pv := q.props[i].val;
					if(pv.tag == JsRead->VOBJ &&
					   pv.o.nkind == OK_ACCESSOR)
						if(id == N_OBJ_LOOKGETTER)
							return pv.o.gfn;
						else
							return pv.o.sfn;
					return mkundef();
				}
			q = q.proto;
		}
		return mkundef();
	}
	if(id == N_OBJ_PROTOACC){
		if(argv == nil || len argv < 1){
			# getter
			if(recv.tag == JsRead->VOBJ){
				if(recv.o.nullproto != 0)
					return mknull();
				if(recv.o.proto != nil)
					return mkobj(recv.o.proto);
				return mkobj(objproto);
			}
			if(recv.tag == JsRead->VSTR)
				return mkobj(strproto);
			if(recv.tag == JsRead->VINT || recv.tag == JsRead->VREAL)
				return mkobj(numproto);
			if(recv.tag == JsRead->VBOOL)
				return mkobj(boolproto);
			return mknull();
		}
		nv := argv[0];
		if(recv.tag != JsRead->VOBJ)
			return mkundef();
		if(nv.tag == JsRead->VNULL)
			recv.o.nullproto = 1;
		else if(nv.tag == JsRead->VOBJ){
			recv.o.proto = nv.o;
			recv.o.nullproto = 0;
		}else
			typethrow("Object prototype may only be an Object or null");
		return mkundef();
	}
	if(id == N_HASOWN){
		nm := "";
		if(argv != nil && len argv >= 1)
			nm = propekey(argv[0]);
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind == OK_PROXY)
			return mkbool(proxy_desc(recv, nm).tag !=
				JsRead->VUNDEF);
		if(recv.tag == JsRead->VFUNC){
			if(isgoney(recv.f, nm))
				return mkbool(0);
			if(nm == "length" || nm == "name" || nm == "prototype")
				return mkbool(1);
			if(getfprop(recv.f, nm).tag != JsRead->VUNDEF)
				return mkbool(1);
			return mkbool(0);
		}
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_BOX &&
		   recv.o.pval.tag == JsRead->VSTR){
			if(nm == "length")
				return mkbool(1);
			bi := arrayname(nm);
			return mkbool(bi >= 0 && bi < len recv.o.pval.s);
		}
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_BOUND){
			if(nm == "name" || nm == "length")
				return mkbool(!hasplain(recv.o,
					"@@gone_" + nm));
			if(nm == "prototype")
				return mkbool(0);
			return mkbool(hasplain(recv.o, nm));
		}
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_GLOBAL)
			return mkbool(find(curg, nm) >= 0);
		if(recv.tag == JsRead->VSTR){
			if(nm == "length")
				return mkbool(1);
			i := arrayname(nm);
			return mkbool(i >= 0 && i < len recv.s);
		}
		if(recv.tag == VNATIVE){
			if(isnatdel(recv.b, nm) || isnatgone(recv.b, nm))
				return mkbool(0);
			if(nm == "name" || nm == "length")
				return mkbool(1);
			if(nm == "prototype")
				return mkbool(intlcidx(recv.b) >= 0 ||
					isnatctor(recv.b));
			if(nativeprops != nil && recv.b >= 0 &&
			   recv.b < len nativeprops && nativeprops[recv.b] != nil &&
			   getplain(nativeprops[recv.b], nm).tag != JsRead->VUNDEF)
				return mkbool(1);
			if(objproto == nil || !hasplain(objproto, nm))
				if(getprop(recv, nm).tag != JsRead->VUNDEF)
					return mkbool(1);
			return mkbool(0);
		}
		if(recv.tag == JsRead->VOBJ){
			o := recv.o;
			if(o.nkind == OK_LIST){
				if(nm == "length")
					return mkbool(1);
				i := arrayname(nm);
				if(i >= 0){
					if(hasplain(o, holekey(i)))
						return mkbool(0);
					return mkbool(i < o.nelem ||
						hasplain(o, elemkey(i)));
				}
				if(hasplain(o, nm) &&
				   !(len nm >= 2 && nm[0:2] == "@@"))
					return mkbool(1);
				return mkbool(0);
			}
			return mkbool(hasplain(o, nm));
		}
		return mkbool(0);
	}
	if(id == N_PROPENUM){
		nm := "";
		if(argv != nil && len argv >= 1)
			nm = propekey(argv[0]);
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind == OK_PROXY){
			dsc := proxy_desc(recv, nm);
			if(dsc.tag != JsRead->VOBJ)
				return mkbool(0);
			return mkbool(truthy(getprop(dsc,
				"enumerable")));
		}
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST){
			o := recv.o;
			if(nm == "length")
				return mkbool(0);
			i := arrayname(nm);
			if(i >= 0){
				if(hasplain(o, holekey(i)))
					return mkbool(0);
				ek := elemkey(i);
				if(hasplain(o, ek))
					return mkbool((pfget(o, ek) & P_NONENUM) == 0);
				return mkbool(i < o.nelem);
			}
			if(hasplain(o, nm))
				return mkbool((pfget(o, nm) & P_NONENUM) == 0);
			return mkbool(0);
		}
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_PLAIN){
			if(!hasplain(recv.o, nm))
				return mkbool(0);
			return mkbool((propflags(recv.o, nm) & 1) == 0);
		}
		return mkbool(0);
	}
	if(id == N_SYM_TOSTRING || id == N_SYM_VALUEOF || id == N_SYM_DESC){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_SYMBOL)
			typethrow("not a symbol");
		if(id == N_SYM_VALUEOF)
			return recv;
		(sd0, sh0) := symdesc(recv.o);
		if(id == N_SYM_DESC){
			dv := getplain(recv.o, "@@symdesc");
			if(dv.tag == JsRead->VSTR)
				return dv;
			if(!sh0)
				return mkundef();
			return mkstr(sd0);
		}
		if(!sh0)
			return mkstr("Symbol()");
		return mkstr("Symbol(" + sd0 + ")");
	}
	if(id == N_SYM_FOR || id == N_SYM_KEYFOR){
		av := argat(argv, 0);
		k := strval(av);
		if(av.tag == JsRead->VOBJ && av.o.nkind == OK_SYMBOL)
			k = av.o.boxed;
		if(id == N_SYM_KEYFOR){
			if(len k > 8 && k[0:8] == "@@sym:f:")
				return mkstr(k[8:]);
			return mkundef();
		}
		o := ref JsRead->Obj;
		o.nkind = OK_SYMBOL;
		o.boxed = "@@sym:f:" + k;
		return mkobj(o);
	}
	if(id == N_SYMBOL){
		symcount++;
		o := ref JsRead->Obj;
		o.nkind = OK_SYMBOL;
		o.boxed = "@@sym:u:" + sys->sprint("%d", symcount);
		if(argv != nil && len argv >= 1 && argv[0].tag != JsRead->VUNDEF)
			o.boxed += ":" + strval(argv[0]);
		return mkobj(o);
	}
	if(id >= N_ARR_EVERY && id <= N_ARR_OF){
		i: int;
		tavalidate(recv);
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind != OK_LIST && ismut(id))
			return array_mutator(id, recv, argv);
		k: int;
		n: int;
		if((id == N_ARR_EVERY || id == N_ARR_SOME ||
		   id == N_ARR_FIND || id == N_ARR_FINDINDEX ||
		   id == N_ARR_FOREACH || id == N_ARR_MAP ||
		   id == N_ARR_FILTER || id == N_ARR_FLATMAP ||
		   id == N_ARR_REDUCE || id == N_ARR_REDUCER ||
		   id == N_ARR_FINDLAST || id == N_ARR_FINDLASTIDX) &&
		   !(recv.tag == JsRead->VOBJ &&
		     recv.o.nkind == OK_LIST))
			numval(toprim(g, rr, getprop(recv, "length"),
				"number"));
		if(id == N_ARR_EVERY || id == N_ARR_SOME ||
		   id == N_ARR_FIND || id == N_ARR_FINDINDEX ||
		   id == N_ARR_FOREACH || id == N_ARR_MAP ||
		   id == N_ARR_FILTER || id == N_ARR_FLATMAP ||
		   id == N_ARR_REDUCE || id == N_ARR_REDUCER ||
		   id == N_ARR_FINDLAST || id == N_ARR_FINDLASTIDX)
			needcb(argv);
		if(id == N_ARR_FLAT || id == N_ARR_FLATMAP ||
		   id == N_ARR_SPLICE || id == N_ARR_TOSPLICED ||
		   id == N_ARR_TOREVERSED || id == N_ARR_TOSORTED ||
		   id == N_ARR_WITH)
			arrspeciescheck(recv);
		if((id == N_ARR_EVERY || id == N_ARR_SOME ||
		   id == N_ARR_FIND || id == N_ARR_FINDINDEX) &&
		   !(recv.tag == JsRead->VOBJ &&
		     recv.o.nkind == OK_LIST)){
			n0 := alenv(recv);
			for(i = 0; i < n0; i++){
				if(!tapresent(recv, sys->sprint("%d", i)))
					continue;
				three := array[3] of JsRead->V;
				three[0] = getindex(recv, mkint(i));
				three[1] = mkint(i);
				three[2] = recv;
				if(recv.tag != JsRead->VOBJ &&
				   recv.tag != JsRead->VFUNC &&
				   recv.tag != VNATIVE)
					three[2] = mkboxprim(recv);
				rv0 := callv(g, rr, argat(argv, 0),
					argat(argv, 1), three);
				if(id == N_ARR_EVERY && !truthy(rv0))
					return mkbool(0);
				if(id == N_ARR_SOME && truthy(rv0))
					return mkbool(1);
				if(id == N_ARR_FIND && truthy(rv0))
					return three[0];
				if(id == N_ARR_FINDINDEX && truthy(rv0))
					return mkint(i);
			}
			if(id == N_ARR_EVERY)
				return mkbool(1);
			if(id == N_ARR_SOME)
				return mkbool(0);
			if(id == N_ARR_FINDINDEX)
				return mkint(-1);
			return mkundef();
		}
		if(id == N_ARR_FROM || id == N_ARR_OF){
			no := newlist();
			if(id == N_ARR_OF){
				if(argv != nil)
					for(i = 0; i < len argv; i++)
						listpush(no, argv[i]);
				return mkobj(no);
			}
			x := argat(argv, 0);
			if(x.tag == JsRead->VUNDEF || x.tag == JsRead->VNULL)
				typethrow("Array.from requires an array-like object");
			mf := argat(argv, 1);
			if(mf.tag != JsRead->VUNDEF && mf.tag != JsRead->VFUNC &&
			   mf.tag != VNATIVE)
				typethrow("Array.from: when provided, the second argument must be a function");
			if(x.tag == JsRead->VOBJ && x.o.nkind == OK_LIST){
				for(i = 0; i < x.o.nelem; i++)
					listpush(no, x.o.elems[i]);
			}else if(x.tag == JsRead->VSTR){
				for(i = 0; i < len x.s; i++)
					listpush(no, mkstr(x.s[i:i+1]));
			}else if(x.tag == JsRead->VOBJ){
				iv := getprop(x, "@@iterator");
				if(iv.tag == JsRead->VFUNC || iv.tag == VNATIVE){
					it := callv(g, rr, iv, x, nil);
					nv := getprop(it, "next");
					for(;;){
						res := callv(g, rr, nv, it, nil);
						if(truthy(getprop(res, "done")))
							break;
						listpush(no, getprop(res, "value"));
					}
				}else{
					n := int numval(getprop(x, "length"));
					for(i = 0; i < n; i++)
						listpush(no, getindex(x, mkint(i)));
				}
			}
			if((mf.tag == JsRead->VFUNC || mf.tag == VNATIVE) && no.nelem > 0){
				for(i = 0; i < no.nelem; i++){
					two := array[2] of JsRead->V;
					two[0] = no.elems[i];
					two[1] = mkint(i);
					no.elems[i] = callv(g, rr, mf, argat(argv, 2), two);
				}
			}
			return mkobj(no);
		}
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("Array.prototype method called on null or undefined");
		orig2 := recv;
		if(recv.tag != JsRead->VOBJ &&
		   recv.tag != JsRead->VFUNC &&
		   recv.tag != VNATIVE)
			orig2 = mkboxprim(recv);
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind == OK_LIST &&
		   recv.o.tstr == "@@args")
			recv = mkobj(materialize(recv));
		if(!(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST)){
			if(recv.tag == JsRead->VBOOL ||
			   recv.tag == JsRead->VINT ||
			   recv.tag == JsRead->VREAL)
				recv = mkobj(materialize(
					mkboxprim(recv)));
			else if(arrayreadok(id) && (recv.tag == JsRead->VSTR ||
			   recv.tag == JsRead->VOBJ ||
			   recv.tag == JsRead->VFUNC ||
			   recv.tag == VNATIVE))
				recv = mkobj(materialize(recv));
			else
				typethrow("Array method called on non-array");
		}
		o := recv.o;
		if(id == N_ARR_EVERY || id == N_ARR_SOME || id == N_ARR_FIND ||
		   id == N_ARR_FINDINDEX){
			cb := argat(argv, 0);
			res := mkbool(0);
			n = o.nelem;
			for(i = 0; i < n; i++){
				if(!tapresent(recv, sys->sprint("%d", i)))
					continue;
				three := array[3] of JsRead->V;
				three[0] = getindex(recv, mkint(i));
				three[1] = mkint(i);
				three[2] = orig2;
				rv := callv(g, rr, cb, argat(argv, 1), three);
				if(id == N_ARR_EVERY && !truthy(rv))
					return mkbool(0);
				if(id == N_ARR_SOME && truthy(rv))
					return mkbool(1);
				if((id == N_ARR_FIND || id == N_ARR_FINDINDEX) && truthy(rv)){
					if(id == N_ARR_FIND)
						return getindex(recv, mkint(i));
					return mkint(i);
				}
			}
			if(id == N_ARR_EVERY)
				return mkbool(1);
			if(id == N_ARR_SOME)
				return mkbool(0);
			if(id == N_ARR_FINDINDEX)
				return mkint(-1);
			return res;
		}
		if(id == N_ARR_REDUCE || id == N_ARR_REDUCER){
			cb := argat(argv, 0);
			have := 0;
			acc: JsRead->V;
			acc = mkundef();
			if(argv != nil && len argv >= 2){
				have = 1;
				acc = argv[1];
			}
			n := o.nelem;
			for(k = 0; k < n; k++){
				idx := k;
				if(id == N_ARR_REDUCER)
					idx = n - 1 - k;
				if(!tapresent(recv, sys->sprint("%d", idx)))
					continue;
				vv9 := getindex(recv, mkint(idx));
				if(!have){
					acc = vv9;
					have = 1;
					continue;
				}
				four := array[4] of JsRead->V;
				four[0] = acc;
				four[1] = vv9;
				four[2] = mkint(idx);
				four[3] = orig2;
				acc = callv(g, rr, cb, mkundef(), four);
			}
			if(!have)
				typethrow("Reduce of empty array with no initial value");
			return acc;
		}
		if(id == N_ARR_LASTINDEX){
			target := argat(argv, 0);
			n = o.nelem;
			if(n == 0)
				return mkint(-1);
			start := n - 1;
			if(argv != nil && len argv >= 2 &&
			   argv[1].tag != JsRead->VUNDEF){
				start = tointarg(argv[1], n - 1);
				if(start < 0)
					start += n;
				if(start >= n)
					start = n - 1;
			}
			if(recv.tag == JsRead->VOBJ && recv.o.takind != 0 &&
			   recv.o.pval.tag == JsRead->VOBJ &&
			   recv.o.pval.o.nkind == OK_ABUF &&
			   recv.o.pval.o.tstr == "detached")
				return mkint(-1);
			for(i = start; i >= 0; i--){
				if(!tapresent(recv, sys->sprint("%d", i)))
					continue;
				if(seqzero(getindex(recv, mkint(i)), target))
					return mkint(i);
			}
			return mkint(-1);
		}
		if(id == N_ARR_AT){
			i := tointarg(argat(argv, 0), 0);
			if(i < 0)
				i += o.nelem;
			if(i < 0 || i >= o.nelem)
				return mkundef();
			return o.elems[i];
		}
		if(id == N_ARR_FILL){
			v := argat(argv, 0);
			lo := 0;
			hi := o.nelem;
			if(argv != nil && len argv >= 2)
				lo = tointarg(argv[1], 0);
			if(argv != nil && len argv >= 3)
				hi = tointarg(argv[2], o.nelem);
			tavalidate(recv);
			if(lo < 0)
				lo += o.nelem;
			if(hi > o.nelem)
				hi = o.nelem;
			if(lo < 0)
				lo = 0;
			if(o.takind != 0){
				if(o.pval.tag == JsRead->VOBJ &&
				   o.pval.o.nkind == OK_ABUF &&
				   o.pval.o.tstr == "detached")
					typethrow("ArrayBuffer is detached");
			}
			if(o.takind != 0)
				v = tacoerce(o.takind, v);
			for(i = lo; i < hi; i++)
				o.elems[i] = v;
			tasynco(o);
			return orig2;
		}
		if(id == N_ARR_COPYWITHIN){
			tgt := tointarg(argat(argv, 0), 0);
			src := tointarg(argat(argv, 1), 0);
			hi := o.nelem;
			if(argv != nil && len argv >= 3)
				hi = tointarg(argv[2], o.nelem);
			if(tgt < 0)
				tgt += o.nelem;
			if(src < 0)
				src += o.nelem;
			if(hi < 0)
				hi += o.nelem;
			if(src < 0)
				src = 0;
			if(tgt < 0)
				tgt = 0;
			if(hi > o.nelem)
				hi = o.nelem;
			if(hi < src)
				hi = src;
			n := hi - src;
			if(n > o.nelem - tgt)
				n = o.nelem - tgt;
			if(n < 0)
				n = 0;
			if(o.takind != 0 && o.pval.tag == JsRead->VOBJ &&
			   o.pval.o.nkind == OK_ABUF &&
			   o.pval.o.tstr == "detached")
				typethrow("ArrayBuffer is detached");
			if(src < tgt && tgt < src + n){
				for(i = n - 1; i >= 0; i--)
					o.elems[tgt+i] = o.elems[src+i];
			}else{
				for(i = 0; i < n; i++)
					o.elems[tgt+i] = o.elems[src+i];
			}
			tasynco(o);
			return orig2;
		}
		if(id == N_ARR_SPLICE){
			if(o.takind == 0 &&
			   (pfget(o, "@@length") & P_NONWRITE) != 0)
				typethrow("attempt to change a readonly array length");
			st := tointarg(argat(argv, 0), 0);
			ni := 0;
			if(argv != nil && len argv > 2)
				ni = len argv - 2;
			if(st < 0)
				st += o.nelem;
			if(st < 0)
				st = 0;
			if(st > o.nelem)
				st = o.nelem;
			dc := o.nelem - st;
			if(argv != nil && len argv >= 2){
				dc = tointarg(argv[1], 0);
				if(dc < 0)
					dc = 0;
				if(dc > o.nelem - st)
					dc = o.nelem - st;
			}
			rem := newlist();
			for(i = 0; i < dc; i++){
				if(tapresent(recv, sys->sprint("%d", st+i)))
					listpush(rem, getindex(recv,
						mkint(st+i)));
				else{
					setplain(rem, holekey(i), mkbool(1));
					listpush(rem, mkundef());
				}
			}
			ne := newlist();
			for(i = 0; i < st; i++)
				listpush(ne, o.elems[i]);
			for(i = 0; i < ni; i++)
				listpush(ne, argv[i+2]);
			for(i = st+dc; i < o.nelem; i++)
				listpush(ne, o.elems[i]);
			o.elems = ne.elems;
			o.nelem = ne.nelem;
			return mkobj(rem);
		}
		if(id == N_ARR_FLAT || id == N_ARR_FLATMAP){
			depth := 1;
			if(argv != nil && len argv >= 1 && id == N_ARR_FLAT)
				depth = tointarg(argv[0], 1);
			vals := newlist();
			if(id == N_ARR_FLAT)
				flatten(o, depth, vals, 100000);
			else{
				cb := argat(argv, 0);
				for(i = 0; i < o.nelem; i++){
					three := array[3] of JsRead->V;
					three[0] = o.elems[i];
					three[1] = mkint(i);
					three[2] = recv;
					v := callv(g, rr, cb, argat(argv, 1), three);
					if(v.tag == JsRead->VOBJ && v.o.nkind == OK_LIST)
						flatten(v.o, 0, vals, 100000);
					else
						listpush(vals, v);
				}
			}
			no := arrspeciescreate(orig2, 0);
			for(i = 0; i < vals.nelem; i++)
				cdefine(no, i, vals.elems[i]);
			setprop(no, "length", mkint(vals.nelem));
			return no;
		}
		if(id == N_ARR_ENTRIES || id == N_ARR_KEYS || id == N_ARR_VALUES){
			mode := 0;
			if(id == N_ARR_ENTRIES)
				mode = 2;
			else if(id == N_ARR_KEYS)
				mode = 1;
			io := ref JsRead->Obj;
			io.nkind = OK_ITER;
			io.pval = recv;
			io.elems = o.elems;
			io.nelem = o.nelem;
			io.etype = mode;
			io.off = 0;
			return mkobj(io);
		}
	}
	if(id == N_PROMISE_CTOR){
		p := newpromise();
		if(newtargetv.tag != JsRead->VUNDEF &&
		   (newtargetv.tag == JsRead->VFUNC ||
		    newtargetv.tag == VNATIVE)){
			pv9 := getprop(newtargetv, "prototype");
			if(pv9.tag == JsRead->VOBJ)
				p.o.proto = pv9.o;
		}
		ex := argat(argv, 0);
		if(ex.tag != JsRead->VFUNC && ex.tag != VNATIVE &&
		   !(ex.tag == JsRead->VOBJ &&
		     (ex.o.nkind == OK_BOUND || ex.o.nkind == OK_PROXY)))
			typethrow("Promise resolver is not a function");
		res := bindfn(mknative(N_PROMISE_RESOLVE), p);
		rej := bindfn(mknative(N_PROMISE_REJECT), p);
		two := array[2] of JsRead->V;
		two[0] = res;
		two[1] = rej;
		{
			callv(g, rr, ex, mkundef(), two);
		} exception e {
		"js: throw" =>
			rejectp(p, throwval);
			throwval.tag = JsRead->VUNDEF;
		"vm:*" =>
			raise e;
		* =>
			raise e;
		}
		return p;
	}
	if(id == N_ERROR_ISERROR){
		v := argat(argv, 0);
		return mkbool(v.tag == JsRead->VOBJ &&
			hasplain(v.o, "@@err"));
	}
	if(id == N_ERR_TOSTRING){
		if(recv.tag != JsRead->VOBJ)
			typethrow("this is not an object");
		nv := getprop(recv, "name");
		nm := "Error";
		if(nv.tag != JsRead->VUNDEF)
			nm = strval(nv);
		mv := getprop(recv, "message");
		ms := "";
		if(mv.tag != JsRead->VUNDEF)
			ms = strval(mv);
		if(nm == "")
			return mkstr(ms);
		if(ms == "")
			return mkstr(nm);
		return mkstr(nm + ": " + ms);
	}
	if(id == N_SUPERR_CTOR){
		errv := argat(argv, 0);
		supv := argat(argv, 1);
		msg := "";
		if(argv != nil && len argv >= 3 &&
		   argv[2].tag != JsRead->VUNDEF)
			msg = strval(argv[2]);
		o := ref JsRead->Obj;
		o.nkind = OK_PLAIN;
		setplain(o, "@@err", mkbool(1));
		setplain(o, "name", mkstr("SuppressedError"));
		setplain(o, "message", mkstr(msg));
		setplain(o, "error", errv);
		setplain(o, "suppressed", supv);
		if(superrproto != nil)
			o.proto = superrproto;
		return mkobj(o);
	}
	if(id == N_DS_CTOR || id == N_ADS_CTOR){
		if(!constructing)
			typethrow("Constructor requires 'new'");
		o := ref JsRead->Obj;
		o.nkind = OK_PLAIN;
		o.proto = dsproto;
		if(id == N_ADS_CTOR)
			o.proto = adsproto;
		setplain(o, "@@dsp", mkbool(0));
		setplain(o, "@@dse", mkobj(newlist()));
		setplain(o, "@@dsa", mkbool(id == N_ADS_CTOR));
		spd2 := subproto();
		if(spd2 != nil)
			o.proto = spd2;
		return mkobj(o);
	}
	if(id == N_DS_USE){
		if(recv.tag != JsRead->VOBJ || !hasplain(recv.o, "@@dse"))
			typethrow("not a DisposableStack");
		if(truthy(getplain(recv.o, "@@dsp")))
			typethrow("DisposableStack already disposed");
		v := argat(argv, 0);
		if(v.tag == JsRead->VUNDEF || v.tag == JsRead->VNULL)
			return v;
		if(v.tag != JsRead->VOBJ && v.tag != JsRead->VFUNC)
			typethrow("value is not an object");
		m := mkundef();
		if(truthy(getplain(recv.o, "@@dsa")))
			m = getprop(v, "@@asyncDispose");
		if(m.tag != JsRead->VFUNC && m.tag != VNATIVE)
			m = getprop(v, "@@dispose");
		if(m.tag != JsRead->VFUNC && m.tag != VNATIVE)
			typethrow("value is not disposable");
		ds_push(recv.o, v, m);
		return v;
	}
	if(id == N_DS_ADOPT){
		if(recv.tag != JsRead->VOBJ || !hasplain(recv.o, "@@dse"))
			typethrow("not a DisposableStack");
		if(truthy(getplain(recv.o, "@@dsp")))
			typethrow("DisposableStack already disposed");
		v := argat(argv, 0);
		m := argat(argv, 1);
		if(!callable(m))
			typethrow("onDispose is not callable");
		ds_push(recv.o, v, m);
		return v;
	}
	if(id == N_DS_DEFER){
		if(recv.tag != JsRead->VOBJ || !hasplain(recv.o, "@@dse"))
			typethrow("not a DisposableStack");
		if(truthy(getplain(recv.o, "@@dsp")))
			typethrow("DisposableStack already disposed");
		m := argat(argv, 0);
		if(!callable(m))
			typethrow("onDispose is not callable");
		ds_push(recv.o, mkundef(), m);
		return mkundef();
	}
	if(id == N_DS_MOVE){
		if(recv.tag != JsRead->VOBJ || !hasplain(recv.o, "@@dse"))
			typethrow("not a DisposableStack");
		if(truthy(getplain(recv.o, "@@dsp")))
			typethrow("DisposableStack already disposed");
		iso := ref JsRead->Obj;
		iso.nkind = OK_PLAIN;
		iso.proto = dsproto;
		if(truthy(getplain(recv.o, "@@dsa"))){
			iso.proto = adsproto;
			setplain(iso, "@@dsa", mkbool(1));
		}else
			setplain(iso, "@@dsa", mkbool(0));
		setplain(iso, "@@dsp", mkbool(0));
		setplain(iso, "@@dse", getplain(recv.o, "@@dse"));
		setplain(recv.o, "@@dse", mkobj(newlist()));
		setplain(recv.o, "@@dsp", mkbool(1));
		return mkobj(iso);
	}
	if(id == N_DS_DISPOSE){
		if(recv.tag != JsRead->VOBJ || !hasplain(recv.o, "@@dse"))
			typethrow("not a DisposableStack");
		return ds_dispose(recv.o, 0);
	}
	if(id == N_ADS_DISPOSEASYNC){
		if(recv.tag != JsRead->VOBJ || !hasplain(recv.o, "@@dse"))
			typethrow("not an AsyncDisposableStack");
		p := newpromise();
		{
			ds_dispose(recv.o, 1);
			resolvep(p, mkundef());
		} exception ex {
		"js: throw" =>
			rejectp(p, throwval);
		* =>
			raise ex;
		}
		return p;
	}
	if(id == N_DS_DISPOSED){
		if(recv.tag != JsRead->VOBJ || !hasplain(recv.o, "@@dse"))
			typethrow("not a DisposableStack");
		return mkbool(truthy(getplain(recv.o, "@@dsp")));
	}
	if(id == N_SPECIES_GET)
		return recv;
	if(id == N_ARR_FROMASYNC){
		items := argat(argv, 0);
		mf := mkundef();
		if(argv != nil && len argv >= 2 &&
		   argv[1].tag != JsRead->VUNDEF){
			mf = argv[1];
			if(!callable(mf))
				typethrow("mapfn is not callable");
		}
		tv := mkundef();
		if(argv != nil && len argv >= 3)
			tv = argv[2];
		ctor := recv;
		if(ctor.tag != JsRead->VFUNC && ctor.tag != VNATIVE)
			ctor = getg(curg, "Array");
		p := newpromise();
		S := ref JsRead->Obj;
		S.nkind = OK_PLAIN;
		setplain(S, "@@p", p);
		setplain(S, "@@idx", mkint(0));
		setplain(S, "@@map", mf);
		setplain(S, "@@this", tv);
		setplain(S, "@@ctor", ctor);
		setplain(S, "@@out", mkobj(newlist()));
		amode := 0;
		av := getprop(items, "@@asyncIterator");
		if(av.tag == JsRead->VFUNC || av.tag == VNATIVE ||
		   (av.tag == JsRead->VOBJ && av.o.nkind == OK_BOUND)){
			setplain(S, "@@ait", callv(g, rr, av, items, nil));
			amode = 1;
		}
		vals := newlist();
		if(amode == 0){
			iv := getprop(items, "@@iterator");
			if(iv.tag == JsRead->VFUNC ||
			   iv.tag == VNATIVE ||
			   (iv.tag == JsRead->VOBJ &&
			    iv.o.nkind == OK_BOUND)){
				it := callv(g, rr, iv, items, nil);
				vals = itercollect(it, 1000000);
			}else{
				lv := getprop(items, "length");
				x0 := numval(toprim(g, rr, lv,
					"number"));
				if(isnanx(x0))
					x0 = 0.0;
				if(x0 < 0.0)
					x0 = 0.0;
				if(x0 > 4294967295.0)
					errthrow(E_RANGE,
						"Invalid array length");
				n0 := truncr(x0);
				for(i := 0; i < n0; i++)
					listpush(vals, agetv(items, i));
			}
		} exception ex {
		"js: throw" =>
			rejectp(p, throwval);
			return p;
		* =>
			raise ex;
		}
		setplain(S, "@@vals", mkobj(vals));
		{
			if(amode != 0)
				fa_anext(g, rr, S);
			else
				fa_step(g, rr, S);
		} exception ex {
		"js: throw" =>
			rejectp(p, throwval);
		* =>
			raise ex;
		}
		return p;
	}
	if(id == N_FA_STEP){
		fa_step(g, rr, recv.o);
		return mkundef();
	}
	if(id == N_FA_VAL){
		S := recv.o;
		outv := getplain(S, "@@out");
		if(outv.tag == JsRead->VOBJ)
			listpush(outv.o, argat(argv, 0));
		{
			if(getplain(S, "@@ait").tag != JsRead->VUNDEF)
				fa_anext(g, rr, S);
			else
				fa_step(g, rr, S);
		} exception ex {
		"js: throw" =>
			fa_reject(S, throwval);
		* =>
			raise ex;
		}
		return mkundef();
	}
	if(id == N_FA_ASTEP){
		S := recv.o;
		res := argat(argv, 0);
		if(res.tag != JsRead->VOBJ)
			typethrow("iterator result is not an object");
		if(truthy(getprop(res, "done"))){
			fa_finish(S);
			return mkundef();
		}
		{
			fa_await_step(g, rr, S,
				getprop(res, "value"));
		} exception ex {
		"js: throw" =>
			fa_reject(S, throwval);
		* =>
			raise ex;
		}
		return mkundef();
	}
	if(id == N_FA_REJ){
		fa_reject(recv.o, argat(argv, 0));
		return mkundef();
	}
	if(id == N_PROMISECAP_EXEC){
		cap := recv.o;
		setplain(cap, "resolve", argat(argv, 0));
		setplain(cap, "reject", argat(argv, 1));
		return mkundef();
	}
	if(id == N_COMBF || id == N_COMBR){
		cb := recv.o;
		S2 := cb.pval.o;
		comb_settle(S2, cb.off, argat(argv, 0),
			id == N_COMBF);
		return mkundef();
	}
	if(id >= N_PROMISE_RESOLVE && id <= N_PROMISE_FINALLY){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_PROMISE)
			typethrow("not a Promise");
		if(id == N_PROMISE_RESOLVE){
			resolvep(recv, argat(argv, 0));
			return mkundef();
		}
		if(id == N_PROMISE_REJECT){
			rejectp(recv, argat(argv, 0));
			return mkundef();
		}
		# finally(cb) behaves like then(cb, cb) with the value passed through
		return thenp(recv, argat(argv, 0), argat(argv, 0));
	}
	if(id >= N_PROMISE_RESOLVE_S && id <= N_PROMISE_ANY){
		i: int;
		if(id == N_PROMISE_RESOLVE_S){
			v := argat(argv, 0);
			if(v.tag == JsRead->VOBJ && v.o.nkind == OK_PROMISE)
				return v;
			p := newpromise();
			resolvep(p, v);
			return p;
		}
		if(id == N_PROMISE_REJECT_S){
			p := newpromise();
			rejectp(p, argat(argv, 0));
			return p;
		}
		src := argat(argv, 0);
		items: ref JsRead->Obj;
		cv := recv;
		if(cv.tag != JsRead->VFUNC && cv.tag != VNATIVE)
			cv = getg(curg, "Promise");
		(p, cres, crej) := newpromisecap(cv);
		{
			items = collectiter(src);
		} exception e {
		"js: throw" =>
			callv(g, rr, crej, mkundef(),
				array[1] of {* => throwval});
			return p;
		* =>
			callv(g, rr, crej, mkundef(),
				array[1] of {* => mkerr(E_TYPE,
					"value is not iterable")});
			return p;
		}
		out := newlist();
		errs := newlist();
		mode := 1;
		if(id == N_PROMISE_RACE)
			mode = 2;
		else if(id == N_PROMISE_ALLSETTLED)
			mode = 3;
		else if(id == N_PROMISE_ANY)
			mode = 4;
		if(mode == 1 || mode == 3){
			out.nelem = items.nelem;
			out.elems = array[items.nelem] of JsRead->V;
			for(i = 0; i < items.nelem; i++)
				out.elems[i] = mkundef();
		}
		S := ref JsRead->Obj;
		S.nkind = OK_PLAIN;
		S.pval = p;
		S.sfn = mkobj(out);
		S.gfn = mkobj(errs);
		S.etype = mode;
		S.nelem = items.nelem;
		setplain(S, "@@res", cres);
		setplain(S, "@@rej", crej);
		if(items.nelem == 0){
			one := array[1] of JsRead->V;
			if(mode == 1 || mode == 3){
				one[0] = mkobj(out);
				callv(g, rr, cres, mkundef(), one);
			}else if(mode == 4){
				one[0] = mkerr(E_ERROR,
					"All promises were rejected");
				callv(g, rr, crej, mkundef(), one);
			}
			return p;
		}
		cresv := getprop(cv, "resolve");
		for(i = 0; i < items.nelem; i++){
			iv := items.elems[i];
			pv: JsRead->V;
			if(iv.tag == JsRead->VOBJ &&
			   iv.o.nkind == OK_PROMISE &&
			   (cresv.tag != JsRead->VFUNC &&
			    cresv.tag != VNATIVE))
				pv = iv;
			else if(cresv.tag == JsRead->VFUNC ||
				cresv.tag == VNATIVE)
				pv = callv(g, rr, cresv, cv,
					array[1] of {* => iv});
			else{
				pv = newpromise();
				resolvep(pv, iv);
			}
			cb := ref JsRead->Obj;
			cb.nkind = OK_PLAIN;
			cb.pval = mkobj(S);
			cb.off = i;
			onf := bindfn(mknative(N_COMBF), mkobj(cb));
			onr := bindfn(mknative(N_COMBR), mkobj(cb));
			combsub(pv, onf, onr);
		}
		return p;
	}
	if(id >= N_REFLECT_GET && id <= N_REFLECT_CONSTRUCT){
		i: int;
		if(id == N_REFLECT_APPLY){
			fv := argat(argv, 0);
			thisv := argat(argv, 1);
			av := argat(argv, 2);
			args: array of JsRead->V;
			if(av.tag == JsRead->VOBJ && av.o.nkind == OK_LIST){
				args = array[av.o.nelem] of JsRead->V;
				for(i = 0; i < av.o.nelem; i++)
					args[i] = av.o.elems[i];
			}
			return callv(g, rr, fv, thisv, args);
		}
		if(id == N_REFLECT_CONSTRUCT){
			fv := argat(argv, 0);
			ntv := argat(argv, 2);
			if(ntv.tag != JsRead->VUNDEF){
				okc := 0;
				if(ntv.tag == JsRead->VFUNC)
					okc = 1;
				else if(ntv.tag == VNATIVE){
					nm := nativeName(ntv.b);
					if((len nm) > 0 && nm[0] >= 'A' && nm[0] <= 'Z')
						okc = 1;
				}else if(ntv.tag == JsRead->VOBJ &&
				         ntv.o.nkind == OK_BOUND &&
				         ntv.o.tstr == ""){
					tgb0 := ntv.o.pval;
					if(tgb0.tag == JsRead->VFUNC ||
					   (tgb0.tag == VNATIVE &&
					    isnatctor(tgb0.b)) ||
					   (tgb0.tag == JsRead->VOBJ &&
					    tgb0.o.nkind == OK_BOUND))
						okc = 1;
				}else if(ntv.tag == JsRead->VOBJ &&
				         ntv.o.nkind == OK_PROXY &&
				         ntv.o.tstr != "revoke")
					okc = 1;
				if(okc == 0)
					typethrow("not a constructor");
			}
			av := argat(argv, 1);
			args: array of JsRead->V;
			if(av.tag == JsRead->VOBJ && av.o.nkind == OK_LIST){
				args = array[av.o.nelem] of JsRead->V;
				for(i = 0; i < av.o.nelem; i++)
					args[i] = av.o.elems[i];
			}
			oldntr := newtargetv;
			if(ntv.tag != JsRead->VUNDEF)
				newtargetv = ntv;
			rv := constructv(g, rr, fv, mkundef(), args);
			newtargetv = oldntr;
			return rv;
		}
		ov := argat(argv, 0);
		if(ov.tag != JsRead->VOBJ && ov.tag != JsRead->VFUNC &&
		   ov.tag != VNATIVE)
			typethrow("Reflect target is not an object");
		kn := propekey(argat(argv, 1));
		if(id == N_REFLECT_GET)
			return getprop(ov, kn);
		if(id == N_REFLECT_SET){
			setok = 1;
			setprop(ov, kn, argat(argv, 2));
			return mkbool(setok);
		}
		if(id == N_REFLECT_HAS)
			return mkbool(hasprop(ov, kn, 0));
		if(id == N_REFLECT_DELETE)
			return mkbool(delprop(ov, mkstr(kn)));
		if(id == N_REFLECT_OWNKEYS)
			return mkobj(ownkeysv(ov));
		if(id == N_REFLECT_DEFINE){
			dsc := descof(argat(argv, 2));
			if(ov.tag == JsRead->VOBJ &&
			   ov.o.nkind == OK_PROXY){
				defok = 1;
				{
					proxy_define(ov, kn, dsc,
						argat(argv, 2));
				} exception ex {
				"js: throw" =>
					defok = 0;
				* =>
					raise ex;
				}
				return mkbool(defok);
			}
			if(ov.tag == JsRead->VOBJ){
				if(ov.o.isns != 0)
					return mkbool(defnsprop(ov.o, kn, dsc));
				return mkbool(defpropobj(ov.o, kn, dsc));
			}else if(ov.tag == JsRead->VFUNC)
				return mkbool(defpropfun(ov.f, kn, dsc));
			return mkbool(1);
		}
		if(id == N_REFLECT_DESC){
			if(ov.tag == JsRead->VOBJ &&
			   ov.o.nkind == OK_PROXY)
				return proxy_desc(ov, kn);
			if(ov.tag == JsRead->VFUNC || ov.tag == VNATIVE){
				vv := getprop(ov, kn);
				if(vv.tag == JsRead->VUNDEF)
					return mkundef();
				d := ref JsRead->Obj;
				d.nkind = OK_PLAIN;
				setplain(d, "value", vv);
				setplain(d, "writable",
					mkbool(kn != "length" &&
						kn != "name"));
				setplain(d, "enumerable", mkbool(0));
				setplain(d, "configurable", mkbool(1));
				return mkobj(d);
			}
			if(ov.o.nkind == OK_PLAIN &&
			   getplain(ov.o, kn).tag == JsRead->VUNDEF)
				return mkundef();
			d := ref JsRead->Obj;
			d.nkind = OK_PLAIN;
			setplain(d, "value", getprop(ov, kn));
			setplain(d, "writable", mkbool(1));
			setplain(d, "enumerable", mkbool(1));
			setplain(d, "configurable", mkbool(1));
			return mkobj(d);
		}
		if(id == N_REFLECT_GETPROTO){
			if(ov.tag == JsRead->VOBJ &&
			   ov.o.nkind == OK_PROXY)
				return proxy_getproto(ov);
			if(ov.tag == JsRead->VFUNC){
				sv9 := getfprop(ov.f, "@@super");
				if(sv9.tag == JsRead->VFUNC ||
				   sv9.tag == VNATIVE)
					return sv9;
				return mkobj(funcproto);
			}
			if(ov.tag == VNATIVE)
				return mkobj(funcproto);
			if(ov.o.nkind == OK_LIST)
				return mkobj(arrproto);
			if(ov.o.proto != nil)
				return mkobj(ov.o.proto);
			return mkobj(objproto);
		}
		if(id == N_REFLECT_SETPROTO){
			if(ov.tag == JsRead->VOBJ &&
			   ov.o.nkind == OK_PROXY)
				return proxy_setproto(ov, argat(argv, 1));
			if(ov.tag != JsRead->VOBJ)
				return mkbool(1);
			return mkbool(setslot(ov.o, argat(argv, 1)));
		}
		if(id == N_REFLECT_ISEXT){
			if(ov.tag == JsRead->VOBJ &&
			   ov.o.nkind == OK_PROXY)
				return proxy_isext(ov);
			return mkbool(ov.o.frozen == 0);
		}
		if(id == N_REFLECT_PREVENT){
			if(ov.tag == JsRead->VOBJ &&
			   ov.o.nkind == OK_PROXY)
				return proxy_prevent(ov);
			ov.o.frozen = 3;
			return mkbool(1);
		}
	}
	if(id == N_TYPEDARRAY_CTOR){
		typethrow("Abstract class TypedArray not directly constructable");
	}
	if(id == N_TA_FROM || id == N_TA_OF){
		k := 0;
		if(recv.tag == VNATIVE && recv.b >= N_TA_INT8 && recv.b <= N_TA_BIGUINT64)
			k = TA_INT8 + (recv.b - N_TA_INT8);
		else
			typethrow("not a typed array constructor");
		if(id == N_TA_OF){
			tmp := newlist();
			if(argv != nil)
				for(i := 0; i < len argv; i++)
					listpush(tmp, argv[i]);
			return mkobj(filltyped(k, tmp));
		}
		x := argat(argv, 0);
		if(x.tag == JsRead->VUNDEF || x.tag == JsRead->VNULL)
			typethrow("cannot convert to object");
		mf := argat(argv, 1);
		if(mf.tag != JsRead->VUNDEF && mf.tag != JsRead->VFUNC &&
		   mf.tag != VNATIVE)
			typethrow("mapper must be a function");
		tmp := newlist();
		iv := getprop(x, "@@iterator");
		if(iv.tag == JsRead->VFUNC || iv.tag == VNATIVE){
			it := callv(g, rr, iv, x, nil);
			nv := getprop(it, "next");
			for(;;){
				res := callv(g, rr, nv, it, nil);
				if(truthy(getprop(res, "done")))
					break;
				listpush(tmp, getprop(res, "value"));
			}
		}else{
			n := alenv(x);
			for(i := 0; i < n; i++)
				listpush(tmp, agetv(x, i));
		}
		if(mf.tag == JsRead->VFUNC || mf.tag == VNATIVE)
			for(i := 0; i < tmp.nelem; i++){
				two := array[2] of JsRead->V;
				two[0] = tmp.elems[i];
				two[1] = mkint(i);
				tmp.elems[i] = callv(g, rr, mf, argat(argv, 2), two);
			}
		return mkobj(filltyped(k, tmp));
	}
	if(id >= N_DVIEW_CTOR && id <= N_DV_SETBU64){
		if(id == N_DVIEW_CTOR){
			bv := argat(argv, 0);
			if(bv.tag != JsRead->VOBJ || bv.o.nkind != OK_ABUF)
				typethrow("DataView requires an ArrayBuffer");
			size := bv.o.off;
			at := toindex(argat(argv, 1), 0);
			ln := size - at;
			if(argv != nil && len argv >= 3)
				ln = toindex(argv[2], ln);
			if(at < 0 || ln < 0 || at + ln > size)
				errthrow(E_RANGE, "Invalid DataView range");
			o := ref JsRead->Obj;
			o.nkind = OK_DVIEW;
			o.pval = bv;
			o.off = at;
			o.nelem = ln;
			spv := subproto();
			if(spv != nil)
				o.proto = spv;
			tabytesof(bv.o);
			o.elems = array[ln] of JsRead->V;
			for(i := 0; i < ln; i++)
				o.elems[i] = mkint(0);
			return mkobj(o);
		}
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_DVIEW)
			typethrow("not a DataView");
		o := recv.o;
		at := toindex(argat(argv, 0), 0);
		width := 1;
		if(id == N_DV_GET16 || id == N_DV_SET16 ||
		   id == N_DV_GETB16 || id == N_DV_SETB16)
			width = 2;
		else if(id == N_DV_GETF16 || id == N_DV_SETF16)
			width = 2;
		else if(id == N_DV_GET32 || id == N_DV_SET32 ||
			id == N_DV_GETB32 || id == N_DV_SETB32 ||
			id == N_DV_GETF32 || id == N_DV_SETF32)
			width = 4;
		else if(id == N_DV_GETF64 || id == N_DV_SETF64 ||
			id == N_DV_GETB64 || id == N_DV_SETB64 ||
			id == N_DV_GETBI64 || id == N_DV_SETBI64 ||
			id == N_DV_GETBU64 || id == N_DV_SETBU64)
			width = 8;
		blim := o.nelem;
		if(o.pval.tag == JsRead->VOBJ &&
		   o.pval.o.nkind == OK_ABUF){
			if(o.pval.o.tstr == "detached")
				typethrow("ArrayBuffer is detached");
			avail := o.pval.o.off - o.off;
			if(avail < blim)
				blim = avail;
		}
		if(at < 0 || at + width > blim)
			errthrow(E_RANGE, "Offset is outside the bounds of the DataView");
		le := 0;
		isset := 0;
		if(id == N_DV_SET8 || id == N_DV_SETB8 || id == N_DV_SET16 ||
		   id == N_DV_SETB16 || id == N_DV_SET32 || id == N_DV_SETB32 ||
		   id == N_DV_SETF32 || id == N_DV_SETF64 || id == N_DV_SETB64 ||
		   id == N_DV_SETF16 || id == N_DV_SETBI64 ||
		   id == N_DV_SETBU64)
			isset = 1;
		if(isset){
			if(argv != nil && len argv >= 3)
				le = truthy(argv[2]);
		}else if(argv != nil && len argv >= 2)
			le = truthy(argv[1]);
		db := o.pval.o;
		tabytesof(db);
		at2 := o.off + at;
		if(id == N_DV_GET8 || id == N_DV_GETB8){
			v := int numval(db.elems[at2]);
			if(id == N_DV_GET8 && v >= 128)
				v -= 256;
			return mkint(v);
		}
		if(id == N_DV_SET8 || id == N_DV_SETB8){
			v := int numval(toprim(g, rr, argat(argv, 1), "number"));
			dvset(db, at2, 1, 1, big (v & 16rFF));
			return mkundef();
		}
		if(id == N_DV_GET16 || id == N_DV_GETB16){
			u := dvget(db, at2, 2, le);
			v := int u;
			if(id == N_DV_GET16 && v >= 32768)
				v -= 65536;
			return mkint(v);
		}
		if(id == N_DV_SET16 || id == N_DV_SETB16){
			v := int numval(toprim(g, rr, argat(argv, 1), "number"));
			dvset(db, at2, 2, le, big (v & 16rFFFF));
			return mkundef();
		}
		if(id == N_DV_GETF16)
			return mkreal(f16dec(int dvget(db, at2, 2, le)));
		if(id == N_DV_SETF16){
			x16 := numval(toprim(g, rr, argat(argv, 1),
				"number"));
			dvset(db, at2, 2, le, big (f16enc(x16) & 16rFFFF));
			return mkundef();
		}
		if(id == N_DV_GET32 || id == N_DV_GETB32){
			u := dvget(db, at2, 4, le);
			if(id == N_DV_GETB32)
				return mknum(real (u & big 16rFFFFFFFF));
			return mkint(int (u & big 16rFFFFFFFF));
		}
		if(id == N_DV_SET32 || id == N_DV_SETB32){
			v := int numval(toprim(g, rr, argat(argv, 1), "number"));
			dvset(db, at2, 4, le, big v & big 16rFFFFFFFF);
			return mkundef();
		}
		if(id == N_DV_GETF32)
			return mkreal(bits32(dvget(db, at2, 4, le)));
		if(id == N_DV_SETF32){
			x := numval(toprim(g, rr, argat(argv, 1), "number"));
			dvset(db, at2, 4, le, enc32(x) & big 16rFFFFFFFF);
			return mkundef();
		}
		if(id == N_DV_GETF64)
			return mkreal(bits64(dvget(db, at2, 8, le)));
		if(id == N_DV_SETF64){
			x := numval(toprim(g, rr, argat(argv, 1), "number"));
			dvset(db, at2, 8, le, enc64(x));
			return mkundef();
		}
		if(id == N_DV_GETB64 || id == N_DV_GETBI64 ||
		   id == N_DV_GETBU64){
			u := dvget(db, at2, 8, le);
			if(id == N_DV_GETBI64 && u >= (big 1 << 63))
				u = u - (big 1 << 64);
			return mkbig(u);
		}
		if(id == N_DV_SETB64 || id == N_DV_SETBI64 ||
		   id == N_DV_SETBU64){
			bv := tobigstrict(argat(argv, 1));
			dvset(db, at2, 8, le, bv & big 16rFFFFFFFFFFFFFFFF);
			return mkundef();
		}
	}
	if((id >= N_ITER_CTOR && id <= N_ITER_FIND) || id == N_ITER_ZIP ||
   id == N_ITER_ZIPKEYED){
		if(id == N_ITER_CTOR){
			if(constructing && newtargetv.tag == VNATIVE &&
			   newtargetv.b == N_ITER_CTOR)
				typethrow("Iterator is not constructible");
			return mkundef();
		}
		if(id == N_ITER_FROM){
			x := argat(argv, 0);
			if(x.tag == JsRead->VOBJ || x.tag == JsRead->VFUNC){
				iv := getprop(x, "@@iterator");
				if(iv.tag == JsRead->VFUNC || iv.tag == VNATIVE)
					return callv(g, rr, iv, x, nil);
				if(getprop(x, "next").tag == JsRead->VFUNC ||
				   getprop(x, "next").tag == VNATIVE){
					io4 := ref JsRead->Obj;
					io4.nkind = OK_ITER;
					io4.pval = x;
					io4.etype = 20;
					return mkobj(io4);
				}
			}
			if(x.tag == JsRead->VSTR){
				iv := getprop(x, "@@iterator");
				return callv(g, rr, iv, x, nil);
			}
			typethrow("Iterator.from: argument is not iterable");
		}
		if(id == N_ITER_CONCAT){
			out := newlist();
			if(argv != nil)
				for(i := 0; i < len argv; i++){
					x := argv[i];
					iv := getprop(x, "@@iterator");
					if(iv.tag != JsRead->VFUNC && iv.tag != VNATIVE)
						continue;
					it := callv(g, rr, iv, x, nil);
					got := itercollect(it, 1000000);
					for(j := 0; j < got.nelem; j++)
						listpush(out, got.elems[j]);
				}
			io := ref JsRead->Obj;
			io.nkind = OK_ITER;
			io.pval = mkobj(out);
			io.elems = out.elems;
			io.nelem = out.nelem;
			io.etype = 0;
			return mkobj(io);
		}
		if(id == N_ITER_ZIP || id == N_ITER_ZIPKEYED){
			inp := argat(argv, 0);
			mode := 0;
			padl := newlist();
			keysl := newlist();
			padit: JsRead->V;
			padit = mkundef();
			if(argv != nil && len argv >= 2 &&
			   argv[1].tag == JsRead->VOBJ){
				mv := getprop(argv[1], "mode");
				if(mv.tag == JsRead->VSTR){
					if(mv.s == "longest")
						mode = 1;
					else if(mv.s == "strict")
						mode = 2;
					else if(mv.s != "shortest")
						typethrow("invalid mode");
				}
				if(mode == 1){
					pvv := getprop(argv[1], "padding");
					if(pvv.tag != JsRead->VUNDEF){
						ivp := getprop(pvv, "@@iterator");
						if(ivp.tag == JsRead->VFUNC ||
						   ivp.tag == VNATIVE)
							padit = callv(g, rr, ivp,
								pvv, nil);
						else if(pvv.tag == JsRead->VOBJ &&
						   (getprop(pvv, "next").tag ==
						    JsRead->VFUNC ||
						    getprop(pvv, "next").tag ==
						    VNATIVE))
							padit = pvv;
						else
							typethrow("padding is not iterable");
					}
				}
			}
			itsl := newlist();
			donesl := newlist();
			if(id == N_ITER_ZIP){
				iv := getprop(inp, "@@iterator");
				if(iv.tag != JsRead->VFUNC &&
				   iv.tag != VNATIVE)
					typethrow("not iterable");
				outer := callv(g, rr, iv, inp, nil);
				for(;;){
					(xv, dd) := iterstep(outer);
					if(dd)
						break;
					if(xv.tag != JsRead->VOBJ &&
					   xv.tag != JsRead->VSTR)
						typethrow("element is not iterable");
					iv2 := getprop(xv, "@@iterator");
					if(iv2.tag == JsRead->VFUNC ||
					   iv2.tag == VNATIVE)
						listpush(itsl,
							callv(g, rr, iv2, xv, nil));
					else if(xv.tag == JsRead->VOBJ &&
					   (getprop(xv, "next").tag ==
					    JsRead->VFUNC ||
					    getprop(xv, "next").tag ==
					    VNATIVE))
						listpush(itsl, xv);
					else
						typethrow("element is not iterable");
					listpush(donesl, mkint(0));
				}
			}else{
				if(inp.tag != JsRead->VOBJ)
					typethrow("argument is not an object");
				ks := objkeys(inp.o);
				for(ki := 0; ki < ks.nelem; ki++){
					kn := strval(ks.elems[ki]);
					xv2 := getprop(inp, kn);
					iv3 := getprop(xv2, "@@iterator");
					listpush(keysl, mkstr(kn));
					if(iv3.tag == JsRead->VFUNC ||
					   iv3.tag == VNATIVE)
						listpush(itsl,
							callv(g, rr, iv3,
								xv2, nil));
					else if(xv2.tag == JsRead->VOBJ &&
					   (getprop(xv2, "next").tag ==
					    JsRead->VFUNC ||
					    getprop(xv2, "next").tag ==
					    VNATIVE))
						listpush(itsl, xv2);
					else
						typethrow("value is not iterable");
					listpush(donesl, mkint(0));
				}
			}
			st := newlist();
			listpush(st, mkint(mode));
			listpush(st, mkobj(keysl));
			listpush(st, mkobj(itsl));
			listpush(st, mkobj(donesl));
			listpush(st, mkobj(padl));
			listpush(st, padit);
			listpush(st, mkint(0));
			ioz := ref JsRead->Obj;
			ioz.nkind = OK_ITER;
			ioz.etype = 40;
			ioz.pval = mkobj(st);
			ioz.nelem = itsl.nelem;
			ioz.off = 0;
			return mkobj(ioz);
		}
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ITER){
			# any object with a callable next works (GetIteratorDirect)
			nv2 := mkundef();
			if(recv.tag == JsRead->VOBJ)
				nv2 = getprop(recv, "next");
			if(recv.tag == JsRead->VOBJ &&
			   (nv2.tag == JsRead->VFUNC || nv2.tag == VNATIVE)){
				io2 := ref JsRead->Obj;
				io2.nkind = OK_ITER;
				io2.pval = recv;
				io2.etype = 20;
				recv = mkobj(io2);
			}else
				typethrow("not an iterator");
		}
		if(id == N_ITER_MAP)
			return mkiterwrap(10, recv, argat(argv, 0), 0);
		if(id == N_ITER_FILTER)
			return mkiterwrap(11, recv, argat(argv, 0), 0);
		if(id == N_ITER_FLATMAP)
			return mkiterwrap(14, recv, argat(argv, 0), 0);
		if(id == N_ITER_TAKE){
			n := int numval(toprim(g, rr, argat(argv, 0), "number"));
			if(n < 0)
				errthrow(E_RANGE, "take count must be positive");
			return mkiterwrap(12, recv, mkundef(), n);
		}
		if(id == N_ITER_DROP){
			n := int numval(toprim(g, rr, argat(argv, 0), "number"));
			if(n < 0)
				errthrow(E_RANGE, "drop count must be positive");
			return mkiterwrap(13, recv, mkundef(), n);
		}
		if(id == N_ITER_TOARRAY)
			return mkobj(itercollect(recv, 1000000));
		if(id == N_ITER_REDUCE){
			cb := argat(argv, 0);
			acc: JsRead->V;
			acc = mkundef();
			have := 0;
			if(argv != nil && len argv >= 2){
				acc = argv[1];
				have = 1;
			}
			for(;;){
				(v, d) := iterstep(recv);
				if(d)
					break;
				if(!have){
					acc = v;
					have = 1;
					continue;
				}
				two := array[2] of JsRead->V;
				two[0] = acc;
				two[1] = v;
				acc = callv(g, rr, cb, mkundef(), two);
			}
			if(!have)
				typethrow("Reduce of empty iterator");
			return acc;
		}
		if(id == N_ITER_FOREACH){
			cb := argat(argv, 0);
			for(;;){
				(v, d) := iterstep(recv);
				if(d)
					break;
				one := array[1] of JsRead->V;
				one[0] = v;
				callv(g, rr, cb, mkundef(), one);
			}
			return mkundef();
		}
		if(id == N_ITER_SOME || id == N_ITER_EVERY || id == N_ITER_FIND){
			cb := argat(argv, 0);
			for(;;){
				(v, d) := iterstep(recv);
				if(d)
					break;
				one := array[1] of JsRead->V;
				one[0] = v;
				if(truthy(callv(g, rr, cb, mkundef(), one))){
					if(id == N_ITER_FIND)
						return v;
					return mkbool(1);
				}
			}
			if(id == N_ITER_SOME)
				return mkbool(0);
			if(id == N_ITER_EVERY)
				return mkbool(1);
			return mkundef();
		}
	}
	if(id == N_ABUF_CTOR || id == N_ABUF_ISVIEW || id == N_ABUF_SLICE ||
	   id == N_ABUF_RESIZE || id == N_ABUF_TRANSFER ||
	   id == N_ABUF_TRANSFERFIXED || id == N_ABUF_TRANSFERIMM ||
	   id == N_ABUF_MAXLEN || id == N_ABUF_RESIZABLE || id == N_ABUF_DETACHED){
		if(id == N_ABUF_ISVIEW){
			av := argat(argv, 0);
			return mkbool(av.tag == JsRead->VOBJ && av.o.nkind == OK_LIST &&
				av.o.takind != 0);
		}
		if(id == N_ABUF_MAXLEN || id == N_ABUF_RESIZABLE ||
		   id == N_ABUF_DETACHED){
			if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ABUF ||
			   recv.o.tstr == "shared")
				typethrow("not an ArrayBuffer");
			if(id == N_ABUF_DETACHED)
				return mkbool(recv.o.tstr == "detached");
			if(id == N_ABUF_MAXLEN)
				return mkint(recv.o.nelem);
			return mkbool(recv.o.nelem > recv.o.off);
		}
		if(id == N_ABUF_RESIZE || id == N_ABUF_TRANSFER ||
		   id == N_ABUF_TRANSFERFIXED || id == N_ABUF_TRANSFERIMM){
			if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ABUF ||
			   recv.o.tstr == "shared")
				typethrow("this value is not an ArrayBuffer");
			bo := recv.o;
			if(bo.tstr == "detached")
				typethrow("ArrayBuffer is detached");
			if(id == N_ABUF_RESIZE){
				if(bo.refkind == 0)
					typethrow("ArrayBuffer is not resizable");
				n := int numval(toprim(g, rr, argat(argv, 0), "number"));
				if(bo.tstr == "detached")
					typethrow("ArrayBuffer is detached");
				if(n < 0)
					n = 0;
				if(n > bo.nelem)
					errthrow(E_RANGE, "invalid ArrayBuffer length");
				if(n > len bo.elems){
					ne4 := array[n] of JsRead->V;
					for(i4 := 0; i4 < len bo.elems; i4++)
						ne4[i4] = bo.elems[i4];
					for(i4 = len bo.elems; i4 < n; i4++)
						ne4[i4] = mkint(0);
					bo.elems = ne4;
				}
				bo.off = n;
				return mkundef();
			}
			n := bo.off;
			if(argv != nil && len argv >= 1 &&
			   argat(argv, 0).tag != JsRead->VUNDEF)
				n = int numval(toprim(g, rr, argat(argv, 0), "number"));
			if(bo.tstr == "detached")
				typethrow("ArrayBuffer is detached");
			if(n < 0)
				n = 0;
			if(n > 67108864)
				errthrow(E_RANGE, "invalid ArrayBuffer length");
			no := ref JsRead->Obj;
			no.nkind = OK_ABUF;
			no.off = n;
			if(id == N_ABUF_TRANSFER)
				no.nelem = bo.nelem;
			else
				no.nelem = n;
			if(id == N_ABUF_TRANSFER)
				no.refkind = bo.refkind;
			no.elems = array[n] of JsRead->V;
			no.takind = bo.takind;
			no.etype = n;
			ncp := bo.off;
			if(ncp > n)
				ncp = n;
			for(i5 := 0; i5 < ncp; i5++)
				no.elems[i5] = bo.elems[i5];
			for(i6 := ncp; i6 < n; i6++)
				no.elems[i6] = mkint(0);
			bo.tstr = "detached";
			bo.off = 0;
			bo.elems = array[0] of JsRead->V;
			return mkobj(no);
		}
		if(id == N_ABUF_SLICE){
			if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ABUF ||
			   recv.o.tstr == "shared")
				typethrow("this value cannot be a SharedArrayBuffer");
			if(recv.o.tstr == "detached")
				typethrow("ArrayBuffer is detached");
			ctor := getprop(recv, "constructor");
			sp := mkundef();
			if(ctor.tag != JsRead->VUNDEF){
				if(!(ctor.tag == JsRead->VOBJ ||
				   ctor.tag == JsRead->VFUNC ||
				   ctor.tag == VNATIVE) ||
				   (ctor.tag == JsRead->VOBJ &&
				    ctor.o.nkind == OK_SYMBOL))
					typethrow("constructor is not an object");
				sp = getprop(ctor, "@@species");
			}
			if(sp.tag == JsRead->VUNDEF || sp.tag == JsRead->VNULL)
				sp = mknative(N_ABUF_CTOR);
			if(sp.tag != JsRead->VFUNC && sp.tag != VNATIVE)
				typethrow("species is not a constructor");
			lo := tointarg(argat(argv, 0), 0);
			hi := recv.o.off;
			if(argv != nil && len argv >= 2)
				hi = tointarg(argv[1], hi);
			if(lo < 0)
				lo = 0;
			if(hi > recv.o.off)
				hi = recv.o.off;
			if(hi < lo)
				hi = lo;
			nl := hi - lo;
			spec := constructv(g, rr, sp, mkundef(),
				array[1] of {* => mkint(nl)});
			if(spec.tag != JsRead->VOBJ ||
			   spec.o.nkind != OK_ABUF)
				typethrow("species did not return an ArrayBuffer");
			if(spec.o.tstr == "shared")
				typethrow("species returned a SharedArrayBuffer");
			if(spec.o == recv.o)
				typethrow("species returned the same ArrayBuffer");
			if(spec.o.tstr == "detached")
				typethrow("species returned a detached ArrayBuffer");
			if(spec.o.off < nl)
				typethrow("species returned a too-small ArrayBuffer");
			spec.o.off = nl;
			if(spec.o.elems == nil || spec.o.etype < nl){
				spec.o.elems = array[nl] of JsRead->V;
				spec.o.etype = nl;
			}
			spec.o.takind = recv.o.takind;
			for(i7 := 0; i7 < nl; i7++)
				spec.o.elems[i7] = recv.o.elems[lo + i7];
			return spec;
		}
		n := int numval(toprim(g, rr, argat(argv, 0), "number"));
		if(n < 0)
			n = 0;
		if(n > 67108864)
			errthrow(E_RANGE, "invalid ArrayBuffer length");
		max := n;
		isres := 0;
		if(argv != nil && len argv >= 2 && argv[1].tag == JsRead->VOBJ){
			mv := getprop(argv[1], "maxByteLength");
			if(mv.tag != JsRead->VUNDEF){
				max = int numval(toprim(g, rr, mv, "number"));
				if(max < n || max > 67108864)
					errthrow(E_RANGE, "invalid maxByteLength");
				isres = 1;
			}
		}
		o := ref JsRead->Obj;
		o.nkind = OK_ABUF;
		o.off = n;
		o.nelem = max;
		o.refkind = isres;
		spa2 := subproto();
		if(spa2 != nil)
			o.proto = spa2;
		return mkobj(o);
	}
	if(id >= N_TA_INT8 && id <= N_TA_BIGUINT64){
		if(newtargetv.tag == JsRead->VUNDEF)
			typethrow("constructor invoked without new");
		k := TA_INT8 + (id - N_TA_INT8);
		x := argat(argv, 0);
		n := 0;
		buf: JsRead->V;
		buf = mkundef();
		if(x.tag == JsRead->VOBJ && x.o.nkind == OK_ABUF){
			boff := 0;
			blen := 0;
			haslen := 0;
			if(argv != nil && len argv >= 2 &&
			   argv[1].tag != JsRead->VUNDEF)
				boff = tointarg(argv[1], 0);
			if(argv != nil && len argv >= 3 &&
			   argv[2].tag != JsRead->VUNDEF){
				blen = tointarg(argv[2], 0);
				haslen = 1;
			}
			if(x.o.tstr == "detached")
				typethrow("buffer is detached");
			nb0 := tabytes(k);
			if(boff < 0)
				errthrow(E_RANGE, "invalid byteOffset");
			if(boff % nb0 != 0)
				errthrow(E_RANGE,
					"byteOffset is not a multiple of the element size");
			if(haslen == 0){
				if(boff > x.o.off)
					errthrow(E_RANGE,
						"byteOffset is out of range");
				if(x.o.refkind == 0 &&
				   (x.o.off - boff) % nb0 != 0)
					errthrow(E_RANGE,
						"buffer length is not a multiple of the element size");
				n = (x.o.off - boff) / nb0;
			}else{
				if(blen < 0 || boff + blen * nb0 > x.o.off)
					errthrow(E_RANGE,
						"invalid typed array length");
				n = blen;
			}
			buf = x;
		}else if(x.tag == JsRead->VOBJ && x.o.nkind == OK_LIST){
			n = x.o.nelem;
			buf = mkundef();
		}else if(x.tag == JsRead->VOBJ){
			if(x.o.nkind == OK_SYMBOL)
				typethrow("Cannot convert a Symbol to a number");
			iv := getprop(x, "@@iterator");
			if(iv.tag == JsRead->VFUNC || iv.tag == VNATIVE){
				tmp := newlist();
				it := callv(g, rr, iv, x, nil);
				nv := getprop(it, "next");
				for(;;){
					res := callv(g, rr, nv, it, nil);
					if(truthy(getprop(res, "done")))
						break;
					listpush(tmp, getprop(res, "value"));
				}
				o := filltyped(k, tmp);
				return mkobj(o);
			}
			ln := getprop(x, "length");
			if(ln.tag != JsRead->VUNDEF){
				nn := int numval(toprim(g, rr, ln, "number"));
				if(nn < 0)
					nn = 0;
				if(nn > 16777216)
					errthrow(E_RANGE, "invalid typed array length");
				o2 := newtyped(k, nn);
				for(i := 0; i < nn; i++)
					o2.elems[i] = tacoerce(k,
						getindex(x, mkint(i)));
				b2 := ref JsRead->Obj;
				b2.nkind = OK_ABUF;
				b2.off = nn * tabytes(k);
				o2.pval = mkobj(b2);
				return mkobj(o2);
			}
			n = 0;
		}else if(x.tag == JsRead->VINT || x.tag == JsRead->VREAL){
			xr := numval(toprim(g, rr, x, "number"));
			if(isnanx(xr) || xr < 0.0)
				errthrow(E_RANGE, "invalid typed array length");
			n = truncr(xr);
		}else if(x.tag != JsRead->VUNDEF){
			if(x.tag == JsRead->VOBJ &&
			   x.o.nkind == OK_SYMBOL)
				typethrow("Cannot convert a Symbol to a number");
			if(x.tag == JsRead->VBIG)
				typethrow("Cannot convert a BigInt to a number");
			if(x.tag == JsRead->VSTR){
				xr := numval(toprim(g, rr, x, "number"));
				if(isnanx(xr) || xr < 0.0)
					errthrow(E_RANGE,
						"invalid typed array length");
				n = truncr(xr);
			}else if(x.tag == JsRead->VBOOL)
				n = x.b;
			else
				n = 0;
		}
		if(n > 16777216)
			errthrow(E_RANGE, "invalid typed array length");
		o := newtyped(k, n);
		sp3 := subproto();
		if(sp3 != nil)
			o.proto = sp3;
		if(x.tag == JsRead->VOBJ && x.o.nkind == OK_LIST){
			for(i := 0; i < o.nelem && i < x.o.nelem; i++)
				o.elems[i] = tacoerce(k, x.o.elems[i]);
		}
		if(buf.tag == JsRead->VOBJ && buf.o.nkind == OK_ABUF){
			bo2 := 0;
			if(argv != nil && len argv >= 2)
				bo2 = tointarg(argv[1], 0);
			o.pval = buf;
			o.off = bo2;
			if(argv == nil || len argv < 3 ||
			   argv[2].tag == JsRead->VUNDEF)
				o.etype = 1;
			bd := buf.o;
			tabytesof(bd);
			nb2 := tabytes(k);
			for(i := 0; i < o.nelem; i++)
				o.elems[i] = tadec1(bd, bo2 + i * nb2, k);
		}
		else{
			b := ref JsRead->Obj;
			b.nkind = OK_ABUF;
			bl := o.nelem * tabytes(k);
			b.off = bl;
			b.nelem = bl;
			b.etype = bl;
			b.takind = 0;
			b.elems = array[bl] of JsRead->V;
			for(i := 0; i < bl; i++)
				b.elems[i] = mkint(0);
			nb3 := tabytes(k);
			for(i = 0; i < o.nelem; i++)
				taenc1(b, i * nb3, k, o.elems[i]);
			o.pval = mkobj(b);
		}
		return mkobj(o);
	}
	if(id >= N_TA_GETLEN && id <= N_TA_GETBUF){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_LIST ||
		   recv.o.takind == 0)
			typethrow("not a typed array");
		tvo := recv.o;
		tasync(tvo);
		det := tvo.pval.tag == JsRead->VOBJ &&
			tvo.pval.o.nkind == OK_ABUF &&
			tvo.pval.o.tstr == "detached";
		if(tvo.pval.tag == JsRead->VOBJ &&
		   tvo.pval.o.nkind == OK_ABUF &&
		   tvo.off + tvo.nelem * tabytes(tvo.takind) >
		   tvo.pval.o.off)
			det = 1;
		case id {
		N_TA_GETLEN =>
			if(det)
				return mkint(0);
			return mkint(tvo.nelem);
		N_TA_GETBYTELEN =>
			if(det)
				return mkint(0);
			return mkint(tvo.nelem * tabytes(tvo.takind));
		N_TA_GETBYTEOFF =>
			if(det)
				return mkint(0);
			return mkint(tvo.off);
		N_TA_GETBUF =>
			return tvo.pval;
		}
	}
	if(id == N_TA_TAG){
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST &&
		   recv.o.takind != 0)
			return mkstr(taname(recv.o.takind));
		return mkundef();
	}
	if(id >= N_TA_SUBARRAY && id <= N_TA_SLICE){
		i: int;
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_LIST ||
		   recv.o.takind == 0)
			typethrow("not a typed array");
		tavalidate(recv);
		o := recv.o;
		if(id == N_TA_SET){
			src := argat(argv, 0);
			at := tointarg(argat(argv, 1), 0);
			if(src.tag == JsRead->VOBJ &&
			   src.o.nkind == OK_LIST){
				for(i := 0; i < src.o.nelem &&
				   at + i < o.nelem; i++)
					o.elems[at+i] = tacoerce(o.takind,
						src.o.elems[i]);
				tasynco(o);
			}else if(src.tag == JsRead->VOBJ){
				tmp3 := newlist();
				iv3 := getprop(src, "@@iterator");
				if(iv3.tag == JsRead->VFUNC ||
				   iv3.tag == VNATIVE){
					it3 := callv(g, rr, iv3, src, nil);
					nv3b := getprop(it3, "next");
					for(;;){
						rs3 := callv(g, rr, nv3b,
							it3, nil);
						if(truthy(getprop(rs3, "done")))
							break;
						listpush(tmp3,
							getprop(rs3, "value"));
					}
				}else{
					ln3 := alenv(src);
					for(i = 0; i < ln3; i++)
						listpush(tmp3,
							agetv(src, i));
				}
				for(i = 0; i < tmp3.nelem &&
				   at + i < o.nelem; i++)
					o.elems[at+i] = tacoerce(o.takind,
						tmp3.elems[i]);
				tasynco(o);
			}else
				typethrow("set source is not an array");
			tavalidate(recv);
			return mkundef();
		}
		lo := tointarg(argat(argv, 0), 0);
		hi := o.nelem;
		if(argv != nil && len argv >= 2)
			hi = tointarg(argv[1], o.nelem);
		if(lo < 0)
			lo += o.nelem;
		if(hi < 0)
			hi += o.nelem;
		if(lo < 0)
			lo = 0;
		if(hi > o.nelem)
			hi = o.nelem;
		if(hi < lo)
			hi = lo;
		if(id == N_TA_SLICE){
			ctor := getprop(mkobj(o), "constructor");
			sp := mkundef();
			if(ctor.tag == JsRead->VFUNC || ctor.tag == VNATIVE ||
			   ctor.tag == JsRead->VOBJ)
				sp = getprop(ctor, "@@species");
			if(sp.tag != JsRead->VUNDEF && sp.tag != JsRead->VNULL){
				if(sp.tag != JsRead->VFUNC &&
				   sp.tag != VNATIVE)
					typethrow("species is not a constructor");
				one := array[1] of JsRead->V;
				one[0] = mkint(hi - lo);
				res := constructv(g, rr, sp, mkundef(), one);
				if(res.tag != JsRead->VOBJ ||
				   res.o.nkind != OK_LIST)
					typethrow("species constructor returned a non-typed array");
				tavalidate(recv);
				for(i = 0; i < hi - lo && i < res.o.nelem; i++)
					res.o.elems[i] = tacoerce(
						res.o.takind, o.elems[lo+i]);
				tasynco(res.o);
				return res;
			}
		}
		tavalidate(recv);
		no := newtyped(o.takind, hi - lo);
		bb := tahasbuf(o);
		nb := tabytes(o.takind);
		if(id == N_TA_SUBARRAY){
			if(bb != nil){
				no.pval = o.pval;
				no.off = o.off + lo * nb;
				for(i = 0; i < no.nelem; i++)
					no.elems[i] = tadec1(bb,
						no.off + i * nb, o.takind);
			}else{
				for(i = 0; i < no.nelem; i++)
					no.elems[i] = o.elems[lo+i];
				no.pval = o.pval;
			}
			return mkobj(no);
		}
		b := ref JsRead->Obj;
		b.nkind = OK_ABUF;
		bl := no.nelem * nb;
		b.off = bl; b.nelem = bl; b.etype = bl; b.takind = 0;
		b.elems = array[bl] of JsRead->V;
		for(i = 0; i < bl; i++)
			b.elems[i] = mkint(0);
		if(bb != nil){
			for(i = 0; i < bl; i++)
				b.elems[i] = bb.elems[o.off + lo * nb + i];
			for(i = 0; i < no.nelem; i++)
				no.elems[i] = tadec1(b, i * nb, o.takind);
		}else{
			for(i = 0; i < no.nelem; i++){
				no.elems[i] = o.elems[lo+i];
				taenc1(b, i * nb, o.takind, no.elems[i]);
			}
		}
		no.pval = mkobj(b);
		return mkobj(no);
	}
	if(id == N_MAP_CTOR || id == N_SET_CTOR ||
	   id == N_WEAKMAP_CTOR || id == N_WEAKSET_CTOR){
		i: int;
		o := ref JsRead->Obj;
		if(id == N_MAP_CTOR || id == N_WEAKMAP_CTOR){
			o.nkind = OK_MAP;
			o.pval = mkobj(newlist());
		}else
			o.nkind = OK_SET;
		o.elems = array[8] of JsRead->V;
		if(id == N_WEAKMAP_CTOR || id == N_WEAKSET_CTOR){
			o.refkind = 1;
			o.proto = wsetproto;
			if(id == N_WEAKMAP_CTOR)
				o.proto = wmapproto;
		}else
			o.refkind = 0;
		spm := subproto();
		if(spm != nil)
			o.proto = spm;
		src := argat(argv, 0);
		if(src.tag == JsRead->VOBJ && src.o.nkind == OK_LIST){
			for(i = 0; i < src.o.nelem; i++){
				item := src.o.elems[i];
				if(o.refkind == 1 && item.tag != JsRead->VOBJ &&
				   item.tag != JsRead->VFUNC)
					typethrow("Weak collections require object keys");
				if(o.nkind == OK_SET){
					dup := 0;
					for(k := 0; k < o.nelem; k++)
						if(samezero(o.elems[k], item))
							dup = 1;
					if(!dup)
						listpush(o, item);
				}else if(item.tag == JsRead->VOBJ &&
					 item.o.nkind == OK_LIST && item.o.nelem >= 1){
					listpush(o, item.o.elems[0]);
					listpush(o.pval.o, item.o.elems[1]);
				}
			}
		}
		return mkobj(o);
	}
	if(id == N_OBJ_GROUPBY){
		items := argat(argv, 0);
		cb := argat(argv, 1);
		if(!callable(cb))
			typethrow("callback is not a function");
		vals := newlist();
		i: int;
		iv := getprop(items, "@@iterator");
		if(iv.tag != JsRead->VFUNC && iv.tag != VNATIVE &&
		   !(iv.tag == JsRead->VOBJ && iv.o.nkind == OK_BOUND))
			typethrow("value is not iterable");
		it := callv(g, rr, iv, items, nil);
		vals = itercollect(it, 1000000);
		res := ref JsRead->Obj;
		res.nkind = OK_PLAIN;
		res.nullproto = 1;
		for(i = 0; i < vals.nelem; i++){
			two := array[2] of JsRead->V;
			two[0] = vals.elems[i];
			two[1] = mkint(i);
			kv := callv(g, rr, cb, mkundef(), two);
			kn := propekey(kv);
			gp := getplain(res, kn);
			if(gp.tag != JsRead->VOBJ){
				grp := newlist();
				listpush(grp, vals.elems[i]);
				setplain(res, kn, mkobj(grp));
			}else
				listpush(gp.o, vals.elems[i]);
		}
		return mkobj(res);
	}
	if(id == N_MAP_GROUPBY){
		items := argat(argv, 0);
		cb := argat(argv, 1);
		if(!callable(cb))
			typethrow("callback is not a function");
		vals: ref JsRead->Obj;
		vals = newlist();
		iv := getprop(items, "@@iterator");
		if(iv.tag == JsRead->VFUNC || iv.tag == VNATIVE){
			it := callv(g, rr, iv, items, nil);
			vals = itercollect(it, 1000000);
		}else{
			n0 := alenv(items);
			for(i := 0; i < n0; i++)
				listpush(vals, getindex(items, mkint(i)));
		}
		mo := ref JsRead->Obj;
		mo.nkind = OK_MAP;
		mo.proto = mapproto;
		vo := newlist();
		mo.pval = mkobj(vo);
		for(i := 0; i < vals.nelem; i++){
			two := array[2] of JsRead->V;
			two[0] = vals.elems[i];
			two[1] = mkint(i);
			kv := callv(g, rr, cb, mkundef(), two);
			at := -1;
			for(j := 0; j < mo.nelem; j++)
				if(samezero(mo.elems[j], kv))
					at = j;
			if(at < 0){
				listpush(mo, kv);
				grp := newlist();
				listpush(grp, vals.elems[i]);
				listpush(vo, mkobj(grp));
			}else{
				gp := vo.elems[at];
				if(gp.tag == JsRead->VOBJ)
					listpush(gp.o, vals.elems[i]);
			}
		}
		return mkobj(mo);
	}
	if(id == N_MAP_SIZE || id == N_SET_SIZE){
		if(recv.tag != JsRead->VOBJ)
			typethrow("not a collection");
		if(id == N_MAP_SIZE && recv.o.nkind == OK_MAP &&
		   recv.o.refkind == 0)
			return mkint(recv.o.nelem);
		if(id == N_SET_SIZE && recv.o.nkind == OK_SET &&
		   recv.o.refkind == 0)
			return mkint(recv.o.nelem);
		typethrow("not a collection");
	}
	if(id >= N_WMAP_SET && id <= N_WSET_DELETE){
		ism := id <= N_WMAP_DELETE;
		if(recv.tag != JsRead->VOBJ ||
		   recv.o.refkind != 1 ||
		   (ism && recv.o.nkind != OK_MAP) ||
		   (!ism && recv.o.nkind != OK_SET))
			typethrow("not a weak collection");
		o := recv.o;
		k := argat(argv, 0);
		at := -1;
		for(i := 0; i < o.nelem; i++)
			if(samezero(o.elems[i], k))
				at = i;
		if(ism){
			vs := o.pval.o;
			if(id == N_WMAP_SET){
				if(k.tag != JsRead->VOBJ &&
				   k.tag != JsRead->VFUNC)
					typethrow("invalid weak key");
				if(at < 0){
					listpush(o, k);
					listpush(vs, argat(argv, 1));
				}else
					vs.elems[at] = argat(argv, 1);
				return recv;
			}
			if(id == N_WMAP_GET){
				if(at < 0)
					return mkundef();
				return vs.elems[at];
			}
			if(id == N_WMAP_HAS)
				return mkbool(at >= 0);
			if(at < 0)
				return mkbool(0);
			for(j := at; j + 1 < o.nelem; j++){
				o.elems[j] = o.elems[j+1];
				vs.elems[j] = vs.elems[j+1];
			}
			o.nelem--;
			vs.nelem--;
			return mkbool(1);
		}
		if(id == N_WSET_ADD){
			if(k.tag != JsRead->VOBJ &&
			   k.tag != JsRead->VFUNC)
				typethrow("invalid weak key");
			if(at < 0)
				listpush(o, k);
			return recv;
		}
		if(id == N_WSET_HAS)
			return mkbool(at >= 0);
		if(at < 0)
			return mkbool(0);
		for(j := at; j + 1 < o.nelem; j++)
			o.elems[j] = o.elems[j+1];
		o.nelem--;
		return mkbool(1);
	}
	if(id >= N_MAP_SET && id <= N_MAP_GETORINSERTCOMPUTED){
		i: int;
		j: int;
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_MAP ||
		   recv.o.refkind != 0)
			typethrow("not a Map");
		o := recv.o;
		vs := o.pval.o;
		if(id == N_MAP_SET){
			k := argat(argv, 0);
			v := argat(argv, 1);
			at := -1;
			for(i = 0; i < o.nelem; i++)
				if(samezero(o.elems[i], k))
					at = i;
			if(at < 0){
				listpush(o, k);
				listpush(vs, v);
			}else
				vs.elems[at] = v;
			return recv;
		}
		if(id == N_MAP_GET || id == N_MAP_HAS){
			k := argat(argv, 0);
			for(i = 0; i < o.nelem; i++)
				if(samezero(o.elems[i], k)){
					if(id == N_MAP_GET)
						return vs.elems[i];
					return mkbool(1);
				}
			if(id == N_MAP_GET)
				return mkundef();
			return mkbool(0);
		}
		if(id == N_MAP_DELETE){
			k := argat(argv, 0);
			for(i = 0; i < o.nelem; i++)
				if(samezero(o.elems[i], k)){
					for(j = i; j + 1 < o.nelem; j++){
						o.elems[j] = o.elems[j+1];
						vs.elems[j] = vs.elems[j+1];
					}
					o.nelem--;
					vs.nelem--;
					return mkbool(1);
				}
			return mkbool(0);
		}
		if(id == N_MAP_CLEAR){
			o.nelem = 0;
			vs.nelem = 0;
			return mkundef();
		}
		if(id == N_MAP_GETORINSERT || id == N_MAP_GETORINSERTCOMPUTED){
			k := argat(argv, 0);
			for(i = 0; i < o.nelem; i++)
				if(veq(o.elems[i], k))
					return vs.elems[i];
			v: JsRead->V;
			if(id == N_MAP_GETORINSERTCOMPUTED){
				cb := argat(argv, 1);
				v = callv(g, rr, cb, mkundef(),
					array[1] of {* => k});
			}else
				v = argat(argv, 1);
			listpush(o, k);
			listpush(vs, v);
			return v;
		}
		if(id == N_MAP_FOREACH){
			cb := argat(argv, 0);
			for(i = 0; i < o.nelem; i++){
				three := array[3] of JsRead->V;
				three[0] = vs.elems[i];
				three[1] = o.elems[i];
				three[2] = recv;
				callv(g, rr, cb, argat(argv, 1), three);
			}
			return mkundef();
		}
		if(id == N_MAP_ENTRIES || id == N_MAP_KEYS || id == N_MAP_VALUES){
			tmp := newlist();
			for(i = 0; i < o.nelem; i++){
				if(id == N_MAP_KEYS)
					listpush(tmp, o.elems[i]);
				else if(id == N_MAP_VALUES)
					listpush(tmp, vs.elems[i]);
				else{
					pair := newlist();
					listpush(pair, o.elems[i]);
					listpush(pair, vs.elems[i]);
					listpush(tmp, mkobj(pair));
				}
			}
			io := ref JsRead->Obj;
			io.nkind = OK_ITER;
			io.pval = mkobj(tmp);
			io.elems = tmp.elems;
			io.nelem = tmp.nelem;
			io.etype = 0;
			io.off = 0;
			return mkobj(io);
		}
	}
	if(id >= N_SET_ADD && id <= N_SET_ISDISJOINT){
		i: int;
		j: int;
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_SET ||
		   recv.o.refkind != 0)
			typethrow("not a Set");
		o := recv.o;
		if(id == N_SET_ADD){
			v := argat(argv, 0);
			found := 0;
			for(i = 0; i < o.nelem; i++)
				if(samezero(o.elems[i], v))
					found = 1;
			if(!found)
				listpush(o, v);
			return recv;
		}
		if(id == N_SET_HAS){
			v := argat(argv, 0);
			for(i = 0; i < o.nelem; i++)
				if(samezero(o.elems[i], v))
					return mkbool(1);
			return mkbool(0);
		}
		if(id == N_SET_DELETE){
			v := argat(argv, 0);
			for(i = 0; i < o.nelem; i++)
				if(samezero(o.elems[i], v)){
					for(j = i; j + 1 < o.nelem; j++)
						o.elems[j] = o.elems[j+1];
					o.nelem--;
					return mkbool(1);
				}
			return mkbool(0);
		}
		if(id == N_SET_CLEAR){
			o.nelem = 0;
			return mkundef();
		}
		if(id == N_SET_UNION || id == N_SET_INTERSECTION ||
		   id == N_SET_DIFFERENCE || id == N_SET_SYMMETRIC ||
		   id == N_SET_ISSUBSET || id == N_SET_ISSUPERSET ||
		   id == N_SET_ISDISJOINT){
			av := argat(argv, 0);
			if(av.tag != JsRead->VOBJ && av.tag != JsRead->VFUNC)
				typethrow("argument is not an object");
			osz := numval(toprim(g, rr, getprop(av, "size"),
				"number"));
			if(isnanx(osz))
				typethrow("size is not a number");
			osz2 := truncr(osz);
			if(real osz2 < 0.0 || osz < 0.0)
				errthrow(E_RANGE, "invalid size");
			hf := getprop(av, "has");
			if(hf.tag != JsRead->VFUNC && hf.tag != VNATIVE &&
			   !(hf.tag == JsRead->VOBJ &&
			     hf.o.nkind == OK_BOUND))
				typethrow("has is not callable");
			kf := getprop(av, "keys");
			if(kf.tag != JsRead->VFUNC && kf.tag != VNATIVE &&
			   !(kf.tag == JsRead->VOBJ &&
			     kf.o.nkind == OK_BOUND))
				typethrow("keys is not callable");
			otherkeys: ref JsRead->Obj;
			otherkeys = newlist();
			if(id == N_SET_UNION || id == N_SET_SYMMETRIC ||
			   id == N_SET_ISSUPERSET){
				kiter := callv(g, rr, kf, av, nil);
				otherkeys = itercollect(kiter, 1000000);
			}
			if(id == N_SET_ISSUBSET){
				if(o.nelem > osz2)
					return mkbool(0);
				for(i = 0; i < o.nelem; i++)
					if(!setrec_has(g, rr, av, hf, o.elems[i]))
						return mkbool(0);
				return mkbool(1);
			}
			if(id == N_SET_ISSUPERSET){
				if(o.nelem < osz2)
					return mkbool(0);
				for(i = 0; i < otherkeys.nelem; i++)
					if(!setloc_has(o, otherkeys.elems[i]))
						return mkbool(0);
				return mkbool(1);
			}
			if(id == N_SET_ISDISJOINT){
				for(i = 0; i < o.nelem; i++)
					if(setrec_has(g, rr, av, hf, o.elems[i]))
						return mkbool(0);
				return mkbool(1);
			}
			res := ref JsRead->Obj;
			res.nkind = OK_SET;
			res.proto = setproto;
			for(i = 0; i < o.nelem; i++){
				inf := 0;
				if(id != N_SET_UNION)
					inf = setrec_has(g, rr, av, hf,
						o.elems[i]);
				if(id == N_SET_UNION ||
				   (id == N_SET_INTERSECTION && inf) ||
				   (id == N_SET_DIFFERENCE && !inf) ||
				   (id == N_SET_SYMMETRIC && !inf))
					listpush(res, o.elems[i]);
			}
			if(id == N_SET_UNION || id == N_SET_SYMMETRIC)
				for(i = 0; i < otherkeys.nelem; i++){
					v := otherkeys.elems[i];
					if(!setloc_has(o, v)){
						dup := 0;
						for(j := 0; j < res.nelem; j++)
							if(veq(res.elems[j], v))
								dup = 1;
						if(!dup)
							listpush(res, v);
					}
				}
			return mkobj(res);
		}
		if(id == N_SET_FOREACH){
			cb := argat(argv, 0);
			for(i = 0; i < o.nelem; i++){
				three := array[3] of JsRead->V;
				three[0] = o.elems[i];
				three[1] = o.elems[i];
				three[2] = recv;
				callv(g, rr, cb, argat(argv, 1), three);
			}
			return mkundef();
		}
		if(id == N_SET_ENTRIES || id == N_SET_KEYS || id == N_SET_VALUES){
			tmp := newlist();
			for(i = 0; i < o.nelem; i++){
				if(id == N_SET_ENTRIES){
					pair := newlist();
					listpush(pair, o.elems[i]);
					listpush(pair, o.elems[i]);
					listpush(tmp, mkobj(pair));
				}else
					listpush(tmp, o.elems[i]);
			}
			io := ref JsRead->Obj;
			io.nkind = OK_ITER;
			io.pval = mkobj(tmp);
			io.elems = tmp.elems;
			io.nelem = tmp.nelem;
			io.etype = 0;
			io.off = 0;
			return mkobj(io);
		}
	}
	if(id >= N_STR_ANCHOR && id <= N_STR_SUP){
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("String.prototype method called on null or undefined");
		body := strval(toprim(g, rr, recv, "string"));
		tag := "b";
		if(id == N_STR_ANCHOR || id == N_STR_LINK){
			arg := strval(toprim(g, rr, argat(argv, 0), "string"));
			if(id == N_STR_ANCHOR){
				if(arg != "")
					return mkstr("<a name=\"" + arg + "\">" + body + "</a>");
				return mkstr("<a name=\"undefined\">" + body + "</a>");
			}
			if(arg != "")
				return mkstr("<a href=\"" + arg + "\">" + body + "</a>");
			return mkstr("<a href=\"undefined\">" + body + "</a>");
		}
		if(id == N_STR_FONTCOLOR){
			arg := strval(toprim(g, rr, argat(argv, 0), "string"));
			return mkstr("<font color=\"" + arg + "\">" + body + "</font>");
		}
		if(id == N_STR_FONTSIZE){
			arg := strval(toprim(g, rr, argat(argv, 0), "string"));
			return mkstr("<font size=\"" + arg + "\">" + body + "</font>");
		}
		if(id == N_STR_BIG)
			tag = "big";
		else if(id == N_STR_BLINK)
			tag = "blink";
		else if(id == N_STR_BOLD)
			tag = "b";
		else if(id == N_STR_FIXED)
			tag = "tt";
		else if(id == N_STR_ITALICS)
			tag = "i";
		else if(id == N_STR_SMALL)
			tag = "small";
		else if(id == N_STR_STRIKE)
			tag = "strike";
		else if(id == N_STR_SUB)
			tag = "sub";
		else if(id == N_STR_SUP)
			tag = "sup";
		return mkstr("<" + tag + ">" + body + "</" + tag + ">");
	}
	if(id == N_STR_FROMCODEPOINT){
		nb := 16;
		if(argv != nil && len argv * 4 > nb)
			nb = len argv * 4;
		buf := array[nb] of byte;
		k := 0;
		if(argv != nil)
			for(i := 0; i < len argv; i++){
				c := int numval(argat(argv, i));
				if(c < 0 || c > 16r10FFFF)
					errthrow(E_RANGE, "Invalid code point");
				if(c < 128)
					buf[k++] = byte c;
				else if(c < 16r800){
					buf[k++] = byte (16rC0 | (c >> 6));
					buf[k++] = byte (16r80 | (c & 16r3F));
				}else if(c < 16r10000){
					buf[k++] = byte (16rE0 | (c >> 12));
					buf[k++] = byte (16r80 | ((c >> 6) & 16r3F));
					buf[k++] = byte (16r80 | (c & 16r3F));
				}else{
					buf[k++] = byte (16rF0 | (c >> 18));
					buf[k++] = byte (16r80 | ((c >> 12) & 16r3F));
					buf[k++] = byte (16r80 | ((c >> 6) & 16r3F));
					buf[k++] = byte (16r80 | (c & 16r3F));
				}
			}
		return mkstr(string buf[0:k]);
	}
	if(id == N_STR_RAW){
		tpl := argat(argv, 0);
		raw := getprop(tpl, "raw");
		out := "";
		if(raw.tag == JsRead->VOBJ && raw.o.nkind == OK_LIST)
			for(i := 0; i < raw.o.nelem; i++){
				out += strval(raw.o.elems[i]);
				if(argv != nil && i + 1 < len argv)
					out += strval(argv[i+1]);
			}
		return mkstr(out);
	}
	if(id == N_ARR_SHIFT || id == N_ARR_UNSHIFT){
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("Array.prototype method called on null or undefined");
		if(recv.tag == JsRead->VSTR)
			typethrow("cannot set property on a string");
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind == OK_LIST &&
		   recv.o.tstr == "@@args")
			recv = mkobj(materialize(recv));
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind != OK_LIST)
			return array_mutator(id, recv, argv);
		if(!(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST)){
			if(recv.tag != JsRead->VSTR && recv.tag != JsRead->VOBJ)
				typethrow("not an array-like");
			recv = mkobj(materialize(recv));
		}
		o := recv.o;
		arrmutcheck(recv);
		if(id == N_ARR_SHIFT){
			if(o.nelem == 0){
				arrmutcheck(recv);
				return mkundef();
			}
			v := getindex(recv, mkint(0));
			arrmutcheck(recv);
			for(i := 0; i + 1 < o.nelem; i++)
				o.elems[i] = o.elems[i+1];
			o.nelem--;
			return v;
		}
		n := 0;
		if(argv != nil)
			n = len argv;
		nn := newlist();
		for(i := 0; i < n; i++)
			listpush(nn, argv[i]);
		nn2 := newlist();
		for(i = 0; i < n; i++){
			if(arrprotoprop(recv, i, nn.elems[i]) == 0)
				listpush(nn2, nn.elems[i]);
		}
		for(i = 0; i < o.nelem; i++)
			listpush(nn2, o.elems[i]);
		arrmutcheck(recv);
		o.elems = nn2.elems;
		o.nelem = nn2.nelem;
		return mkint(o.nelem);
	}
	if(id >= N_DATE_SETYEAR && id <= N_DATE_SETMS){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_DATE)
			typethrow("this is not a Date object");
		(y, mo, d, h, mi, sec, msec, wd) := dateparts(recv.o.dval);
		argc := 0;
		if(argv != nil)
			argc = len argv;
		nan := 0;
		av := array[4] of real;
		have := array[4] of int;
		for(k := 0; k < 4; k++){
			have[k] = k < argc;
			if(have[k]){
				av[k] = numval(toprim(g, rr, argv[k],
					"number"));
				if(isnanx(av[k]))
					nan = 1;
			}else
				av[k] = 0.0;
		}
		if(id == N_DATE_SETYEAR){
			yv := int av[0];
			if(yv >= 0 && yv <= 99)
				yv += 1900;
			y = yv;
		}else if(id == N_DATE_SETFULL){
			y = int av[0];
			if(have[1])
				mo = int av[1] + 1;
			if(have[2])
				d = int av[2];
		}else if(id == N_DATE_SETMONTH){
			mo = int av[0] + 1;
			if(have[1])
				d = int av[1];
		}else if(id == N_DATE_SETDATE){
			d = int av[0];
		}else if(id == N_DATE_SETHOURS){
			h = int av[0];
			if(have[1])
				mi = int av[1];
			if(have[2])
				sec = int av[2];
			if(have[3])
				msec = int av[3];
		}else if(id == N_DATE_SETMINS){
			mi = int av[0];
			if(have[1])
				sec = int av[1];
			if(have[2])
				msec = int av[2];
		}else if(id == N_DATE_SETSECS){
			sec = int av[0];
			if(have[1])
				msec = int av[1];
		}else
			msec = int av[0];
		if(nan){
			recv.o.dval = infval() - infval();
			return mkreal(recv.o.dval);
		}
		ms := real daysfrom(y, mo, d) * 86400000.0 +
			real (((h * 60 + mi) * 60 + sec) * 1000 + msec);
		recv.o.dval = ms;
		return mkreal(ms);
	}
	if(id == N_DV_GETLEN || id == N_DV_GETOFF){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_DVIEW)
			typethrow("not a DataView");
		if(id == N_DV_GETLEN)
			return mkint(recv.o.nelem);
		return mkint(recv.o.off);
	}
	if(id == N_ABUF_GETLEN){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_ABUF ||
		   recv.o.tstr == "shared")
			typethrow("not an ArrayBuffer");
		return mkint(recv.o.off);
	}
	if(id >= N_ARR_FINDLAST && id <= N_ARR_TOSTRING){
		i: int;
		j: int;
		tavalidate(recv);
		if(id == N_ARR_TOSTRING){
			if(recv.tag == JsRead->VUNDEF ||
			   recv.tag == JsRead->VNULL)
				typethrow("Array.prototype.toString called on null or undefined");
			jf := getprop(recv, "join");
			if(callable(jf))
				return callv(g, rr, jf, recv, nil);
			return native(N_OBJ_TOSTRING, g, rr, recv, nil);
		}
		if(id == N_ARR_FINDLAST || id == N_ARR_FINDLASTIDX)
			needcb(argv);
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind == OK_LIST &&
		   recv.o.tstr == "@@args")
			recv = mkobj(materialize(recv));
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("Array.prototype method called on null or undefined");
		if(id == N_ARR_TOREVERSED || id == N_ARR_TOSORTED ||
		   id == N_ARR_TOSPLICED || id == N_ARR_WITH)
			arrspeciescheck(recv);
		if(!(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST)){
			if(recv.tag == JsRead->VBOOL ||
			   recv.tag == JsRead->VINT ||
			   recv.tag == JsRead->VREAL)
				recv = mkobj(materialize(
					mkboxprim(recv)));
			else if(arrayreadok(id) && (recv.tag == JsRead->VSTR ||
			   recv.tag == JsRead->VOBJ ||
			   recv.tag == JsRead->VFUNC ||
			   recv.tag == VNATIVE))
				recv = mkobj(materialize(recv));
			else
				typethrow("Array method called on non-array");
		}
		o := recv.o;
		if(id == N_ARR_FINDLAST || id == N_ARR_FINDLASTIDX){
			cb := argat(argv, 0);
			for(i = o.nelem - 1; i >= 0; i--){
				three := array[3] of JsRead->V;
				three[0] = o.elems[i];
				three[1] = mkint(i);
				three[2] = recv;
				if(truthy(callv(g, rr, cb, mkundef(), three))){
					if(id == N_ARR_FINDLAST)
						return o.elems[i];
					return mkint(i);
				}
			}
			if(id == N_ARR_FINDLASTIDX)
				return mkint(-1);
			return mkundef();
		}
		if(id == N_ARR_TOREVERSED || id == N_ARR_TOSORTED){
			no := newlist();
			for(i = 0; i < o.nelem; i++)
				listpush(no, o.elems[i]);
			if(id == N_ARR_TOREVERSED){
				np := newlist();
				for(i = no.nelem - 1; i >= 0; i--)
					listpush(np, no.elems[i]);
				return mkobj(np);
			}
			# insertion sort, same comparison rules as sort
			cmp := argat(argv, 0);
			for(i = 1; i < no.nelem; i++){
				v := no.elems[i];
				j := i - 1;
				while(j >= 0){
					c := 0;
					if(cmp.tag == JsRead->VFUNC){
						two := array[2] of JsRead->V;
						two[0] = no.elems[j];
						two[1] = v;
						c = int numval(callv(g, rr, cmp, mkundef(), two));
					}else
						c = strcmp2(strval(no.elems[j]), strval(v));
					if(c <= 0)
						break;
					no.elems[j+1] = no.elems[j];
					j--;
				}
				no.elems[j+1] = v;
			}
			return mkobj(no);
		}
		if(id == N_ARR_TOSPLICED){
			no := newlist();
			st := tointarg(argat(argv, 0), 0);
			if(st < 0)
				st += o.nelem;
			if(st < 0)
				st = 0;
			if(st > o.nelem)
				st = o.nelem;
			dc := 0;
			if(argv != nil && len argv >= 2){
				dc = tointarg(argv[1], 0);
				if(dc < 0)
					dc = 0;
				if(dc > o.nelem - st)
					dc = o.nelem - st;
			}
			for(i = 0; i < st; i++)
				listpush(no, o.elems[i]);
			if(argv != nil)
				for(i = 2; i < len argv; i++)
					listpush(no, argv[i]);
			for(i = st+dc; i < o.nelem; i++)
				listpush(no, o.elems[i]);
			return mkobj(no);
		}
		if(id == N_ARR_WITH){
			idx := tointarg(argat(argv, 0), 0);
			if(idx < 0)
				idx += o.nelem;
			if(idx < 0 || idx >= o.nelem)
				errthrow(E_RANGE, "index out of range");
			no := newlist();
			for(i = 0; i < o.nelem; i++){
				if(i == idx)
					listpush(no, argat(argv, 1));
				else
					listpush(no, o.elems[i]);
			}
			return mkobj(no);
		}
		if(id == N_ARR_TOLOCALE){
			out := "";
			for(i = 0; i < o.nelem; i++){
				if(i > 0)
					out += ",";
				if(hasplain(o, holekey(i)))
					continue;
				el := getindex(recv, mkint(i));
				if(el.tag == JsRead->VUNDEF ||
				   el.tag == JsRead->VNULL)
					continue;
				ef := getprop(el, "toLocaleString");
				if(!callable(ef))
					ef = getprop(el, "toString");
				if(!callable(ef))
					typethrow("toLocaleString is not callable");
				out += strval(callv(g, rr, ef, el, nil));
			}
			return mkstr(out);
		}
	}
	if(id >= N_STR_SUBSTR && id <= N_STR_CODEPOINT){
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("String.prototype method called on null or undefined");
		sx := strval(toprim(g, rr, recv, "string"));
		if(id == N_STR_SUBSTR){
			st := tointarg(argat(argv, 0), 0);
			n := len sx - st;
			if(st < 0){
				st += len sx;
				if(st < 0)
					st = 0;
			}
			if(argv != nil && len argv >= 2)
				n = tointarg(argv[1], n);
			if(n < 0)
				n = 0;
			if(st + n > len sx)
				n = len sx - st;
			return mkstr(sx[st:st+n]);
		}
		if(id == N_STR_AT){
			i := tointarg(argat(argv, 0), 0);
			if(i < 0)
				i += len sx;
			if(i < 0 || i >= len sx)
				return mkundef();
			return mkstr(sx[i:i+1]);
		}
		if(id == N_STR_TRIMSTART){
			i := 0;
			while(i < len sx){
				(w, k) := wscp(sx, i);
				if(!w)
					break;
				i += k;
			}
			return mkstr(sx[i:]);
		}
		if(id == N_STR_TRIMEND){
			last := 0;
			j := 0;
			while(j < len sx){
				(w, k) := wscp(sx, j);
				if(!w)
					last = j + k;
				j += k;
			}
			return mkstr(sx[0:last]);
		}
		if(id == N_STR_LOCALEUP)
			return mkstr(strmap(sx, 1));
		if(id == N_STR_LOCALELOW)
			return mkstr(strmap(sx, 0));
		if(id == N_STR_LOCALECMP)
			return mkint(strcmp2(sx, strval(argat(argv, 0))));
		if(id == N_STR_NORMALIZE)
			return mkstr(sx);
		if(id == N_STR_SEARCH){
			sv := argat(argv, 0);
			if(rxisrx(sv)){
				rxparse(sv.o.boxed, sv.o.off);
				(st, en) := rxfind(sx, 0);
				if(st < 0) return mkint(-1);
				return mkint(st);
			}
			return mkint(indexof(sx, strval(sv)));
		}
		if(id == N_STR_MATCH){
			mv := argat(argv, 0);
			if(rxisrx(mv) && rxisrx(mv)){
				exf := getprop(mv, "exec");
				builtin := exf.tag == VNATIVE && exf.b == N_REGEX_EXEC;
				if(!builtin && (exf.tag == JsRead->VFUNC ||
				   exf.tag == VNATIVE ||
				   (exf.tag == JsRead->VOBJ &&
				    exf.o.nkind == OK_BOUND))){
					gl := (mv.o.off & 1) != 0;
					if(!gl){
						one := array[1] of JsRead->V;
						one[0] = mkstr(sx);
						return callv(g, rr, exf, mv, one);
					}
					setprop(mv, "lastIndex", mkint(0));
					no := newlist();
					for(li := 0; li < 1000000; li++){
						one := array[1] of JsRead->V;
						one[0] = mkstr(sx);
						r := callv(g, rr, exf, mv, one);
						if(r.tag == JsRead->VNULL)
							break;
						if(r.tag != JsRead->VOBJ)
							typethrow("exec result is not an object");
						listpush(no, getprop(r, "0"));
					}
					setprop(mv, "lastIndex", mkint(0));
					if(no.nelem == 0)
						return mknull();
					return mkobj(no);
				}
			}
			if(rxisrx(mv)){
				o := mv.o;
				rxparse(o.boxed, o.off);
				if((o.off & 32) != 0 && (o.off & 1) == 0){
					# sticky without global: one anchored match
					cur := tointarg(getprop(mv, "lastIndex"), 0);
					if(cur < 0)
						cur = 0;
					(st, en) := rxfind(sx, cur);
					if(st != cur){
						setprop(mv, "lastIndex", mkint(0));
						if(!setok)
							typethrow("cannot set lastIndex");
						return mknull();
					}
					setprop(mv, "lastIndex", mkint(en));
					if(!setok)
						typethrow("cannot set lastIndex");
					rxinput = sx;
					rxlast = sx[st:en];
					rxleft = sx[0:st];
					rxright = sx[en:];
					one2 := newlist();
					listpush(one2, mkstr(sx[st:en]));
					d2 := ref JsRead->Obj;
					d2.nkind = OK_LIST;
					d2.elems = one2.elems;
					d2.nelem = one2.nelem;
					setplain(d2, "index", mkint(st));
					setplain(d2, "input", mkstr(sx));
					return mkobj(d2);
				}
				if((o.off & 1) != 0){
					no := newlist();
					cur := 0;
					for(;;){
						(st, en) := rxfind(sx, cur);
						if(st < 0)
							break;
						if((o.off & 32) != 0 && st != cur)
							break;
						listpush(no, mkstr(sx[st:en]));
						rxinput = sx;
						rxlast = sx[st:en];
						rxleft = sx[0:st];
						rxright = sx[en:];
						if(en > st)
							cur = en;
						else if(st < len sx)
							cur = st + 1;
						else
							break;
					}
					setprop(mv, "lastIndex", mkint(0));
					if(!setok)
						typethrow("cannot set lastIndex");
					if(no.nelem == 0)
						return mknull();
					return mkobj(no);
				}
				(st, en) := rxfind(sx, 0);
				if(st < 0)
					return mknull();
				rxinput = sx;
				rxlast = sx[st:en];
				rxleft = sx[0:st];
				rxright = sx[en:];
				no := newlist();
				listpush(no, mkstr(sx[st:en]));
				for(gq := 1; gq < rxng && gq < 64; gq++){
					if(rxsave[gq] >= 0 && rxend[gq] >= rxsave[gq])
						listpush(no, mkstr(sx[rxsave[gq]:rxend[gq]]));
					else
						listpush(no, mkundef());
				}
				d := ref JsRead->Obj;
				d.nkind = OK_LIST;
				d.elems = no.elems;
				d.nelem = no.nelem;
				setplain(d, "index", mkint(st));
				hq := 0;
				for(gq = 1; gq < rxng && gq < 64; gq++)
					if(rxgnames[gq] != "")
						hq = 1;
				if(hq != 0){
					gbq := ref JsRead->Obj;
					gbq.nkind = OK_PLAIN;
					gbq.nullproto = 1;
					for(gq = 1; gq < rxng && gq < 64; gq++){
						nmq := rxgnames[gq];
						if(nmq == "" || hasplain(gbq, nmq))
							continue;
						gpq := rxnamepick(nmq);
						if(gpq >= 0 && rxsave[gpq] >= 0 &&
						   rxend[gpq] >= rxsave[gpq])
							setplain(gbq, nmq,
							  mkstr(sx[rxsave[gpq]:rxend[gpq]]));
						else
							setplain(gbq, nmq, mkundef());
					}
					setplain(d, "groups", mkobj(gbq));
				}else
					setplain(d, "groups", mkundef());
				if((o.off & 64) != 0){
					ia2 := newlist();
					p02 := newlist();
					listpush(p02, mkint(st));
					listpush(p02, mkint(en));
					listpush(ia2, mkobj(p02));
					for(gq = 1; gq < rxng && gq < 64; gq++){
						if(rxsave[gq] >= 0 &&
						   rxend[gq] >= rxsave[gq]){
							pi2 := newlist();
							listpush(pi2,
								mkint(rxsave[gq]));
							listpush(pi2,
								mkint(rxend[gq]));
							listpush(ia2, mkobj(pi2));
						}else
							listpush(ia2, mkundef());
					}
					if(hq != 0){
						gi2 := ref JsRead->Obj;
						gi2.nkind = OK_PLAIN;
						gi2.nullproto = 1;
						for(gq = 1; gq < rxng && gq < 64; gq++){
							nmq2 := rxgnames[gq];
							if(nmq2 == "" || hasplain(gi2, nmq2))
								continue;
							gpq2 := rxnamepick(nmq2);
							if(gpq2 >= 0 &&
							   rxsave[gpq2] >= 0 &&
							   rxend[gpq2] >=
							   rxsave[gpq2]){
								pi3 := newlist();
								listpush(pi3,
								 mkint(rxsave[gpq2]));
								listpush(pi3,
								 mkint(rxend[gpq2]));
								setplain(gi2, nmq2,
								 mkobj(pi3));
							}else
								setplain(gi2, nmq2,
								 mkundef());
						}
						setplain(ia2, "groups", mkobj(gi2));
					}
					setplain(d, "indices", mkobj(ia2));
				}
				setplain(d, "input", mkstr(sx));
				return mkobj(d);
			}
			pat := symstr(mv);
			at := indexof(sx, pat);
			if(at < 0)
				return mknull();
			no := newlist();
			listpush(no, mkstr(pat));
			return mkobj(no);
		}
		if(id == N_STR_MATCHALL){
			mv := argat(argv, 0);
			if(mv.tag != JsRead->VUNDEF &&
			   mv.tag != JsRead->VNULL && isobjv(mv) != 0){
				mm := getprop(mv, "@@matchAll");
				if((mm.tag == JsRead->VFUNC ||
				    mm.tag == VNATIVE ||
				    (mm.tag == JsRead->VOBJ &&
				     (mm.o.nkind == OK_BOUND ||
				      mm.o.nkind == OK_PROXY))) &&
				   !(mm.tag == VNATIVE &&
				     mm.b == N_REGEX_SYM_MATCHALL)){
					one := array[1] of JsRead->V;
					one[0] = mkstr(sx);
					return callv(g, rr, mm, mv, one);
				}
			}
			if(rxisrx(mv) && !rxfastok(mv)){
				tm0 := rxmatchallg(g, rr, mv, sx, 1);
				io0 := ref JsRead->Obj;
				io0.nkind = OK_ITER;
				io0.pval = mkobj(tm0);
				io0.elems = tm0.elems;
				io0.nelem = tm0.nelem;
				io0.etype = 0;
				io0.off = 0;
				return mkobj(io0);
			}
			if(!rxisrx(mv))
				mv = mkregex(symstr(mv), "g");
			o := mv.o;
			if((o.off & 1) == 0)
				typethrow("matchAll requires a global regular expression");
			rxparse(o.boxed, o.off);
			tmp := newlist();
			cur := 0;
			for(;;){
				(st, en) := rxfind(sx, cur);
				if(st < 0)
					break;
				m := ref JsRead->Obj;
				m.nkind = OK_LIST;
				listpush(m, mkstr(sx[st:en]));
				for(gm := 1; gm < rxng && gm < 64; gm++){
					if(rxsave[gm] >= 0 && rxend[gm] >= rxsave[gm])
						listpush(m, mkstr(sx[rxsave[gm]:rxend[gm]]));
					else
						listpush(m, mkundef());
				}
				setplain(m, "index", mkint(st));
				setplain(m, "input", mkstr(sx));
				gb2 := ref JsRead->Obj;
				gb2.nkind = OK_PLAIN;
				gb2.nullproto = 1;
				hm := 0;
				for(gm = 1; gm < rxng && gm < 64; gm++)
					if(rxgnames[gm] != "")
						hm = 1;
				if(hm != 0){

					for(gm = 1; gm < rxng && gm < 64; gm++){
						nm7 := rxgnames[gm];
						if(nm7 == "" || hasplain(gb2, nm7))
							continue;
						gp7 := rxnamepick(nm7);
						if(gp7 >= 0 && rxsave[gp7] >= 0 &&
						   rxend[gp7] >= rxsave[gp7])
							setplain(gb2, nm7,
							  mkstr(sx[rxsave[gp7]:rxend[gp7]]));
						else
							setplain(gb2, nm7, mkundef());
					}
					setplain(m, "groups", mkobj(gb2));
				}else
					setplain(m, "groups", mkundef());
				listpush(tmp, mkobj(m));
				rxinput = sx;
				rxlast = sx[st:en];
				rxleft = sx[0:st];
				rxright = sx[en:];
				if(en > st)
					cur = en;
				else if(st < len sx)
					cur = st + 1;
				else
					break;
			}
			io := ref JsRead->Obj;
			io.nkind = OK_ITER;
			io.pval = mkobj(tmp);
			io.elems = tmp.elems;
			io.nelem = tmp.nelem;
			io.etype = 0;
			io.off = 0;
			return mkobj(io);
		}
		if(id == N_STR_REPLACEALL){
			av := argat(argv, 0);
			if(rxisrx(av))
				return mkstr(rxreplaceg(g, rr, av, sx,
					argat(argv, 1)));
			a := strval(av);
			b := strval(argat(argv, 1));
			if(a == "")
				return mkstr(sx);
			out := "";
			for(i := 0; i + len a <= len sx; ){
				if(sx[i:i+len a] == a){
					out += b;
					i += len a;
				}else{
					out += sx[i:i+1];
					i++;
				}
			}
			out += sx[i:];
			return mkstr(out);
		}
		if(id == N_STR_CODEPOINT){
			i := tointarg(argat(argv, 0), 0);
			if(i < 0 || i >= len sx)
				return mkundef();
			return mkint(int sx[i]);
		}
	}
	if(id == N_DATE_TOJSON){
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("this is not an object");
		tobj := recv;
		issym := recv.tag == JsRead->VOBJ &&
			recv.o.nkind == OK_SYMBOL;
		if(recv.tag != JsRead->VOBJ && recv.tag != JsRead->VFUNC &&
		   recv.tag != VNATIVE){
			issym = recv.tag == JsRead->VOBJ;
			tobj = mkboxprim(recv);
		}
		if(!issym){
			tv := toprim(g, rr, tobj, "number");
			if(tv.tag == JsRead->VREAL &&
			   (isnanx(tv.r) || isinfx(tv.r)))
				return mknull();
		}
		tf := getprop(tobj, "toISOString");
		if(!callable(tf))
			typethrow("toISOString is not a function");
		return callv(g, rr, tf, tobj, nil);
	}
	if(id == N_DATE_TOTEMPORALINSTANT){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_DATE)
			typethrow("Date.prototype.toTemporalInstant called on incompatible receiver");
		rv4 := recv.o.dval;
		if(isnanx(rv4))
			errthrow(E_RANGE, "invalid date");
		msb := real2big(rv4);
		secb := msb / big 1000;
		nsb := int (msb - secb * big 1000) * 1000000;
		if(nsb < 0){
			secb--;
			nsb += 1000000000;
		}
		du := ref JsRead->Obj;
		du.nkind = OK_PLAIN;
		du.cls = TD_INSTANT;
		du.tsec = secb;
		du.tnsec = nsb;
		du.tstr = "UTC";
		return mkobj(du);
	}
	if(id == N_SYM_TOPRIM){
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_BOX &&
		   recv.o.pval.tag == JsRead->VOBJ &&
		   recv.o.pval.o.nkind == OK_SYMBOL)
			return recv.o.pval;
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_SYMBOL)
			return recv;
		typethrow("not a symbol");
	}
	if(id == N_DATE_TOPRIM){
		if(recv.tag != JsRead->VOBJ)
			typethrow("Date.prototype[Symbol.toPrimitive] called on non-object");
		h := symstr(argat(argv, 0));
		if(h != "string" && h != "number" && h != "default")
			typethrow("invalid hint");
		if(h == "string"){
			tf := getprop(recv, "toString");
			if(tf.tag == JsRead->VFUNC || tf.tag == VNATIVE){
				rv := callv(g, rr, tf, recv, nil);
				if(rv.tag != JsRead->VOBJ &&
				   rv.tag != JsRead->VFUNC)
					return rv;
			}
			vf := getprop(recv, "valueOf");
			if(vf.tag == JsRead->VFUNC || vf.tag == VNATIVE){
				rv2 := callv(g, rr, vf, recv, nil);
				if(rv2.tag != JsRead->VOBJ &&
				   rv2.tag != JsRead->VFUNC)
					return rv2;
			}
			typethrow("Cannot convert object to primitive value");
		}
		if(recv.o.nkind != OK_DATE)
			typethrow("this is not a Date object");
		return mkreal(recv.o.dval);
	}
	if(id >= N_DATE_TZOFF && id <= N_DATE_LOCALESTR){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_DATE)
			typethrow("this is not a Date object");
		if(id == N_DATE_TZOFF)
			return mkint(0);
		if(id == N_DATE_SETTIME){
			ms := numval(toprim(g, rr, argat(argv, 0), "number"));
			recv.o.dval = ms;
			return mkreal(ms);
		}
		(y, mo, d, h, mi, sec, msec, wd) := dateparts(recv.o.dval);
		if(id == N_DATE_GETYEAR)
			return mkint(y - 1900);
		if(recv.o.dval != recv.o.dval)
			return mkstr("Invalid Date");
		if(id == N_DATE_DATESTR || id == N_DATE_TIMESTR ||
		   id == N_DATE_UTCSTR || id == N_DATE_LOCALESTR){
			dy := array[7] of {"Sun", "Mon", "Tue", "Wed",
				"Thu", "Fri", "Sat"};
			dm := array[12] of {"Jan", "Feb", "Mar", "Apr",
				"May", "Jun", "Jul", "Aug", "Sep", "Oct",
				"Nov", "Dec"};
			if(id == N_DATE_DATESTR)
				return mkstr(sys->sprint("%s %s %02d %04d",
					dy[wd], dm[mo - 1], d, y));
			if(id == N_DATE_TIMESTR)
				return mkstr(sys->sprint(
					"%02d:%02d:%02d GMT+0000 (Coordinated Universal Time)",
					h, mi, sec));
			if(id == N_DATE_LOCALESTR)
				return mkstr(sys->sprint(
					"%s %s %02d %04d %02d:%02d:%02d GMT+0000 (Coordinated Universal Time)",
					dy[wd], dm[mo - 1], d, y, h, mi, sec));
			return mkstr(sys->sprint("%s, %02d %s %04d %02d:%02d:%02d GMT",
				dy[wd], d, dm[mo - 1], y, h, mi, sec));
		}
		return mkstr(datefmt(recv.o));
	}
	if(id >= N_OBJ_NAMES && id <= N_OBJ_SETPROTO){
		i: int;
		k: int;
		if(id == N_OBJ_IS){
			a := argat(argv, 0);
			b := argat(argv, 1);
			if((a.tag == JsRead->VINT || a.tag == JsRead->VREAL) &&
			   (b.tag == JsRead->VINT || b.tag == JsRead->VREAL)){
				x := numval(a);
				y := numval(b);
				if(isnanx(x) && isnanx(y))
					return mkbool(1);
				if(x == 0.0 && y == 0.0)
					return mkbool(1.0 / x == 1.0 / y);
				return mkbool(x == y);
			}
			return mkbool(veq(a, b));
		}
		if(id == N_OBJ_SYMBOLS)
			return mkobj(newlist());
		if(id == N_OBJ_CREATE){
			no := ref JsRead->Obj;
			no.nkind = OK_PLAIN;
			pa := argat(argv, 0);
			if(pa.tag == JsRead->VOBJ)
				no.proto = pa.o;
			else if(pa.tag == JsRead->VNULL)
				no.nullproto = 1;
			else
				typethrow("Object prototype may only be an Object or null");
			if(argv != nil && len argv > 1 && argv[1].tag != JsRead->VUNDEF)
				defpropsall(mkobj(no), argv[1]);
			return mkobj(no);
		}
		ov := argat(argv, 0);
		if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_GLOBAL){
			if(id == N_OBJ_NAMES || id == N_OBJ_KEYITER ||
			   id == N_OBJ_VALUES || id == N_OBJ_ENTRIES){
				out := newlist();
				for(i = 0; i < g.n; i++){
					if(id == N_OBJ_NAMES || id == N_OBJ_KEYITER)
						listpush(out, mkstr(g.names[i]));
					else if(id == N_OBJ_VALUES)
						listpush(out, g.vals[i]);
					else{
						pair := newlist();
						listpush(pair, mkstr(g.names[i]));
						listpush(pair, g.vals[i]);
						listpush(out, mkobj(pair));
					}
				}
				return mkobj(out);
			}
			if(ov.tag == JsRead->VFUNC || ov.tag == VNATIVE){
				if(id == N_OBJ_NAMES || id == N_OBJ_KEYITER ||
				   id == N_OBJ_VALUES || id == N_OBJ_ENTRIES ||
				   id == N_OBJ_OWNNAMES){
					ks := newlist();
					namesonly := id != N_OBJ_VALUES &&
						id != N_OBJ_ENTRIES;
					if(ov.tag == JsRead->VFUNC){
						listpush(ks, mkstr("length"));
						listpush(ks, mkstr("name"));
						listpush(ks, mkstr("prototype"));
						for(i := 0; i < ov.f.nprop; i++){
							nm := ov.f.props[i].name;
							if(len nm >= 2 && nm[0:2] == "@@")
								continue;
							if(len nm >= 1 && nm[0] == '#')
								continue;
							if(nm == "length" || nm == "name" ||
							   nm == "prototype")
								continue;
							if(!namesonly && (ov.f.props[i].flags & 1) != 0)
								continue;
							listpush(ks, mkstr(nm));
						}
					}else{
						listpush(ks, mkstr("length"));
						listpush(ks, mkstr("name"));
					}
					if(id == N_OBJ_NAMES || id == N_OBJ_KEYITER ||
					   id == N_OBJ_OWNNAMES)
						return mkobj(ks);
					no := newlist();
					for(i = 0; i < ks.nelem; i++){
						v := getprop(ov, strval(ks.elems[i]));
						if(id == N_OBJ_VALUES)
							listpush(no, v);
						else{
							pair := newlist();
							listpush(pair, ks.elems[i]);
							listpush(pair, v);
							listpush(no, mkobj(pair));
						}
					}
					return mkobj(no);
				}
				kn := propekey(argat(argv, 1));
				if(id == N_OBJ_DEFPROP){
					setprop(ov, kn, argat(argv, 2));
					return mkbool(1);
				}
				if(id == N_OBJ_ASSIGN){
					if(argv != nil)
						for(k := 1; k < len argv; k++){
							src := argv[k];
							if(src.tag != JsRead->VOBJ)
								continue;
							so := src.o;
							for(i := 0; i < so.nprop; i++)
								setprop(ov, so.props[i].name,
									getprop(src, so.props[i].name));
						}
					return ov;
				}
			}
			if(id == N_OBJ_DESC){
				kn := propekey(argat(argv, 1));
				gi := find(g, kn);
				if(gi < 0){
					gv := getg(g, kn);
					if(gv.tag == JsRead->VUNDEF)
						return mkundef();
					dd := ref JsRead->Obj;
					dd.nkind = OK_PLAIN;
					setplain(dd, "value", gv);
					setplain(dd, "writable", mkbool(1));
					setplain(dd, "enumerable", mkbool(0));
					setplain(dd, "configurable", mkbool(1));
					return mkobj(dd);
				}
				d := ref JsRead->Obj;
				d.nkind = OK_PLAIN;
				setplain(d, "value", g.vals[gi]);
				setplain(d, "writable", mkbool(1));
				setplain(d, "enumerable", mkbool(0));
				setplain(d, "configurable", mkbool(1));
				return mkobj(d);
			}
			if(id == N_OBJ_PROTO || id == N_OBJ_SETPROTO)
				return mkobj(objproto);
			if(id == N_OBJ_ISEXT)
				return mkbool(1);
			if(id == N_OBJ_ISFROZEN || id == N_OBJ_ISSEALED)
				return mkbool(0);
			if(id == N_OBJ_FREEZE || id == N_OBJ_SEAL ||
			   id == N_OBJ_PREVENT || id == N_OBJ_ASSIGN)
				return ov;
		}
		if(ov.tag != JsRead->VOBJ){
			if((ov.tag == JsRead->VFUNC ||
			    ov.tag == VNATIVE) &&
			   (id == N_OBJ_OWNNAMES || id == N_OBJ_NAMES ||
			    id == N_OBJ_KEYITER || id == N_OBJ_VALUES ||
			    id == N_OBJ_ENTRIES)){
				ks := newlist();
				namesonly := id == N_OBJ_OWNNAMES ||
					id == N_OBJ_NAMES || id == N_OBJ_KEYITER;
				if(!namesonly)
					namesonly = 0;
				if(id == N_OBJ_OWNNAMES ||
				   id == N_OBJ_NAMES || id == N_OBJ_KEYITER){
					if(ov.tag == JsRead->VFUNC){
						if(!hasfprop(ov.f, "length") ||
						   getfprop(ov.f,"length").tag !=
						    JsRead->VUNDEF)
							listpush(ks, mkstr("length"));
						if(!hasfprop(ov.f, "name") ||
						   getfprop(ov.f,"name").tag !=
						    JsRead->VUNDEF)
							listpush(ks, mkstr("name"));
						if(!isgoney(ov.f, "prototype") &&
						   id == N_OBJ_OWNNAMES)
							listpush(ks,
							 mkstr("prototype"));
						for(i := 0; i < ov.f.nprop; i++){
							nm := ov.f.props[i].name;
							if(len nm >= 2 &&
							   nm[0:2] == "@@")
								continue;
							if(len nm >= 1 && nm[0] == '#')
								continue;
							if(nm == "length" ||
							   nm == "name" ||
							   nm == "prototype")
								continue;
							if(id == N_OBJ_NAMES ||
							   id == N_OBJ_KEYITER)
								if((ov.f.props[i].flags
								    & 1) != 0)
									continue;
							listpush(ks, mkstr(nm));
						}
					}else{
						listpush(ks, mkstr("length"));
						listpush(ks, mkstr("name"));
						if(id == N_OBJ_OWNNAMES &&
						   nativeprops != nil &&
						   ov.b >= 0 &&
						   ov.b < len nativeprops &&
						   nativeprops[ov.b] != nil)
							for(i := 0;
							    i < nativeprops[ov.b].nprop;
							    i++)
								listpush(ks, mkstr(
								 nativeprops[ov.b].props[i].name));
					}
					return mkobj(ks);
				}
				if(ov.tag == JsRead->VFUNC){
					listpush(ks, mkstr("length"));
					listpush(ks, mkstr("name"));
					for(i := 0; i < ov.f.nprop; i++){
						nm := ov.f.props[i].name;
						if(len nm >= 2 && nm[0:2] == "@@")
							continue;
						if(len nm >= 1 && nm[0] == '#')
							continue;
						if(nm == "length" || nm == "name")
							continue;
						if((ov.f.props[i].flags & 1) != 0)
							continue;
						listpush(ks, mkstr(nm));
					}
				}
				no := newlist();
				for(i := 0; i < ks.nelem; i++){
					v := getprop(ov, strval(ks.elems[i]));
					if(id == N_OBJ_VALUES)
						listpush(no, v);
					else{
						pair := newlist();
						listpush(pair, ks.elems[i]);
						listpush(pair, v);
						listpush(no, mkobj(pair));
					}
				}
				return mkobj(no);
			}
			if(id == N_OBJ_PROTO || id == N_OBJ_SETPROTO){
				if(id == N_OBJ_SETPROTO)
					return ov;
				if(ov.tag == VNATIVE && ov.b >= N_TA_INT8 &&
				   ov.b <= N_TA_BIGUINT64)
					return mknative(N_TYPEDARRAY_CTOR);
				if(ov.tag == JsRead->VFUNC){
					svg2 := getfprop(ov.f, "@@super");
					if(svg2.tag == JsRead->VFUNC ||
					   svg2.tag == VNATIVE)
						return svg2;
					return mkobj(funcproto);
				}
				if(ov.tag == VNATIVE)
					return mkobj(funcproto);
				if(ov.tag == JsRead->VUNDEF || ov.tag == JsRead->VNULL)
					typethrow("cannot convert to object");
				return mkobj(objproto);
			}
			if(ov.tag == JsRead->VSTR &&
			   (id == N_OBJ_NAMES || id == N_OBJ_KEYITER ||
			    id == N_OBJ_VALUES || id == N_OBJ_ENTRIES)){
				ks := newlist();
				for(i = 0; i < len ov.s; i++){
					if(id == N_OBJ_NAMES)
						listpush(ks, mkstr(sys->sprint("%d", i)));
					else if(id == N_OBJ_KEYITER)
						listpush(ks, mkstr(sys->sprint("%d", i)));
					else if(id == N_OBJ_VALUES)
						listpush(ks, mkstr(ov.s[i:i+1]));
					else{
						pair := newlist();
						listpush(pair, mkstr(sys->sprint("%d", i)));
						listpush(pair, mkstr(ov.s[i:i+1]));
						listpush(ks, mkobj(pair));
					}
				}
				if(id == N_OBJ_NAMES)
					listpush(ks, mkstr("length"));
				return mkobj(ks);
			}
			if(ov.tag == JsRead->VFUNC || ov.tag == VNATIVE){
				if(id == N_OBJ_PROTO ||
				   id == N_OBJ_SETPROTO || id == N_OBJ_ISEXT ||
				   id == N_OBJ_ISFROZEN || id == N_OBJ_ISSEALED ||
				   id == N_OBJ_FREEZE || id == N_OBJ_SEAL ||
				   id == N_OBJ_PREVENT){
					if(id == N_OBJ_PROTO && ov.tag == JsRead->VFUNC){
						svg := getfprop(ov.f, "@@super");
						if(svg.tag == JsRead->VFUNC ||
						   svg.tag == VNATIVE)
							return svg;
					}
					if(id == N_OBJ_PROTO)
						return mkobj(funcproto);
					if(id == N_OBJ_ISEXT)
						return mkbool(1);
					if(id == N_OBJ_ISFROZEN ||
					   id == N_OBJ_ISSEALED)
						return mkbool(0);
					return ov;
				}
				if(id == N_OBJ_NAMES || id == N_OBJ_KEYITER ||
				   id == N_OBJ_VALUES || id == N_OBJ_ENTRIES){
					ks := newlist();
					namesonly := id == N_OBJ_NAMES || id == N_OBJ_KEYITER;
					if(ov.tag == JsRead->VFUNC){
						listpush(ks, mkstr("length"));
						listpush(ks, mkstr("name"));
						listpush(ks, mkstr("prototype"));
						for(i := 0; i < ov.f.nprop; i++){
							nm := ov.f.props[i].name;
							if(len nm >= 2 && nm[0:2] == "@@")
								continue;
							if(len nm >= 1 && nm[0] == '#')
								continue;
							if(nm == "length" || nm == "name" ||
							   nm == "prototype")
								continue;
							if(!namesonly && (ov.f.props[i].flags & 1) != 0)
								continue;
							listpush(ks, mkstr(nm));
						}
					}else{
						listpush(ks, mkstr("length"));
						listpush(ks, mkstr("name"));
					}
					if(id == N_OBJ_NAMES || id == N_OBJ_KEYITER ||
					   id == N_OBJ_OWNNAMES)
						return mkobj(ks);
					no := newlist();
					for(i = 0; i < ks.nelem; i++){
						v := getprop(ov, strval(ks.elems[i]));
						if(id == N_OBJ_VALUES)
							listpush(no, v);
						else{
							pair := newlist();
							listpush(pair, ks.elems[i]);
							listpush(pair, v);
							listpush(no, mkobj(pair));
						}
					}
					return mkobj(no);
				}
				kn := propekey(argat(argv, 1));
				if(id == N_OBJ_DEFPROP){
					setprop(ov, kn, argat(argv, 2));
					return mkbool(1);
				}
				if(id == N_OBJ_ASSIGN){
					if(argv != nil)
						for(k := 1; k < len argv; k++){
							src := argv[k];
							if(src.tag != JsRead->VOBJ)
								continue;
							so := src.o;
							for(i := 0; i < so.nprop; i++)
								setprop(ov, so.props[i].name,
									getprop(src, so.props[i].name));
						}
					return ov;
				}
			}
			if(id == N_OBJ_DESC){
				kn := propekey(argat(argv, 1));
				if(ov.tag == VNATIVE && ov.b == N_PROXY_CTOR &&
				   kn == "prototype")
					return mkundef();
				if(ov.tag == JsRead->VFUNC || ov.tag == VNATIVE){
					if(ov.tag == VNATIVE && nativeprops != nil &&
					   ov.b >= 0 && ov.b < len nativeprops &&
					   nativeprops[ov.b] != nil){
						nv := getplain(nativeprops[ov.b], kn);
						dd := ref JsRead->Obj;
						dd.nkind = OK_PLAIN;
						if(nv.tag == JsRead->VOBJ && nv.o.nkind == OK_ACCESSOR){
							setplain(dd, "get", nv.o.gfn);
							setplain(dd, "set", nv.o.sfn);
							setplain(dd, "enumerable", mkbool(0));
							setplain(dd, "configurable", mkbool(1));
							return mkobj(dd);
						}
						if(nv.tag != JsRead->VUNDEF){
							setplain(dd, "value", nv);
							setplain(dd, "writable", mkbool(
								callable(nv)));
							setplain(dd, "enumerable", mkbool(0));
							setplain(dd, "configurable",
								mkbool(kn != "prototype" &&
								(propflags(
								nativeprops[ov.b], kn) &
								P_NONCONF) == 0));
							return mkobj(dd);
						}
					}
					if(ov.tag == VNATIVE && kn != "name" &&
					   kn != "length" && kn != "prototype" &&
					   (objproto == nil || !hasplain(objproto, kn)) &&
					   getprop(ov, kn).tag != JsRead->VUNDEF){
						dd2 := ref JsRead->Obj;
						dd2.nkind = OK_PLAIN;
						setplain(dd2, "value", getprop(ov, kn));
						setplain(dd2, "writable", mkbool(
							callable(getprop(ov, kn))));
						setplain(dd2, "enumerable", mkbool(0));
						setplain(dd2, "configurable", mkbool(1));
						return mkobj(dd2);
					}
					if(kn != "name" && kn != "length" &&
					   kn != "prototype" &&
					   !(ov.tag == JsRead->VFUNC &&
					     getfprop(ov.f, kn).tag != JsRead->VUNDEF))
						return mkundef();
					d := ref JsRead->Obj;
					d.nkind = OK_PLAIN;
					setplain(d, "value", getprop(ov, kn));
					setplain(d, "writable",
						mkbool(kn != "name" &&
							kn != "length" &&
							kn != "prototype"));
					setplain(d, "enumerable", mkbool(0));
					setplain(d, "configurable",
						mkbool(kn != "prototype" &&
							!(ov.tag == VNATIVE &&
							  isnatctor(ov.b) &&
							  kn == "prototype")));
					return mkobj(d);
				}
				return mkundef();
			}
			if(id == N_OBJ_ISEXT)
				return mkbool(1);
			if(id == N_OBJ_ISFROZEN || id == N_OBJ_ISSEALED)
				return mkbool(0);
			if(id == N_OBJ_FREEZE || id == N_OBJ_SEAL || id == N_OBJ_PREVENT)
				return ov;
			if(id == N_OBJ_ASSIGN)
				return ov;
			typethrow("Object operation on non-object");
		}
		o := ov.o;
		if(id == N_OBJ_PROTO && o.nkind == OK_PROXY)
			return proxy_getproto(ov);
		if(id == N_OBJ_SETPROTO && o.nkind == OK_PROXY){
			proxy_setproto(ov, argat(argv, 1));
			return ov;
		}
		if(id == N_OBJ_PROTO || id == N_OBJ_SETPROTO){
			if(id == N_OBJ_SETPROTO){
				if(!setslot(o, argat(argv, 1)))
					typethrow("cannot set prototype");
				return ov;
			}
			if(o.nkind == OK_LIST){
				if(o.takind != 0){
					k := o.takind - TA_INT8;
					if(k >= 0 && k < 11 &&
					   taprotos[k] != nil)
						return mkobj(taprotos[k]);
					return mkobj(taproto);
				}
				return mkobj(arrproto);
			}
			if(o.nkind == OK_ABUF)
				return mkobj(abufproto);
			if(o.nkind == OK_BOUND)
				return mkobj(funcproto);
			if(o.nkind == OK_DVIEW)
				return mkobj(dvproto);
			if(o.nullproto != 0)
				return mknull();
			if(o.proto != nil)
				return mkobj(o.proto);
			return mkobj(objproto);
		}
		if(id == N_OBJ_OWNNAMES){
			if(o.isns != 0)
				return mkobj(objkeys(o));
			return mkobj(objkeysall(o));
		}
		if(id == N_OBJ_NAMES || id == N_OBJ_KEYITER || id == N_OBJ_VALUES ||
		   id == N_OBJ_ENTRIES){
			ks := objkeys(o);
			if(id == N_OBJ_NAMES || id == N_OBJ_KEYITER)
				return mkobj(ks);
			no := newlist();
			for(i = 0; i < ks.nelem; i++){
				v := getprop(ov, strval(ks.elems[i]));
				if(id == N_OBJ_VALUES)
					listpush(no, v);
				else{
					pair := newlist();
					listpush(pair, ks.elems[i]);
					listpush(pair, v);
					listpush(no, mkobj(pair));
				}
			}
			return mkobj(no);
		}
		if(id == N_OBJ_DESCS){
			if(ov.tag != JsRead->VOBJ && ov.tag != JsRead->VFUNC &&
			   ov.tag != VNATIVE)
				typethrow("Object.getOwnPropertyDescriptors called on non-object");
			no := ref JsRead->Obj;
			no.nkind = OK_PLAIN;
			if(ov.tag == JsRead->VOBJ){
				ks := objkeysall(ov.o);
				for(i := 0; i < ks.nelem; i++){
					kn := strval(ks.elems[i]);
					aa := array[2] of JsRead->V;
					aa[0] = ov;
					aa[1] = mkstr(kn);
					dv := native(N_OBJ_DESC, g, rr, recv, aa);
					if(dv.tag != JsRead->VUNDEF)
						setplain(no, kn, dv);
				}
			}else{
				fk := array[] of {"name", "length", "prototype"};
				for(i := 0; i < len fk; i++){
					kn := fk[i];
					aa := array[2] of JsRead->V;
					aa[0] = ov;
					aa[1] = mkstr(kn);
					dv := native(N_OBJ_DESC, g, rr, recv, aa);
					if(dv.tag != JsRead->VUNDEF)
						setplain(no, kn, dv);
				}
			}
			return mkobj(no);
		}
		if(id == N_OBJ_DESC){
			kn := propekey(argat(argv, 1));
			if(ov.tag == VNATIVE && ov.b == N_PROXY_CTOR &&
			   kn == "prototype")
				return mkundef();
			if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_PROXY)
				return proxy_desc(ov, kn);
			if(ov.tag == JsRead->VOBJ &&
			   ov.o.nkind == OK_BOUND &&
			   (kn == "name" || kn == "length") &&
			   !hasplain(ov.o, "@@gone_" + kn)){
				dd := ref JsRead->Obj;
				dd.nkind = OK_PLAIN;
				setplain(dd, "value", getprop(ov, kn));
				setplain(dd, "writable", mkbool(0));
				setplain(dd, "enumerable", mkbool(0));
				setplain(dd, "configurable", mkbool(1));
				return mkobj(dd);
			}
			d := ref JsRead->Obj;
			d.nkind = OK_PLAIN;
			if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_LIST){
				ao := ov.o;
				if(kn == "length"){
					if(ao.takind != 0)
						return mkundef();
					if(ao.tstr == "@@args"){
						if(hasplain(ao, "@@gone_length"))
							return mkundef();
						setplain(d, "value",
							mkint(ao.off));
						setplain(d, "writable", mkbool(1));
						setplain(d, "enumerable", mkbool(0));
						setplain(d, "configurable", mkbool(1));
						return mkobj(d);
					}
					setplain(d, "value",
						mkint(ao.nelem));
					setplain(d, "writable", mkbool(
						(pfget(ao, "@@length") & P_NONWRITE) == 0));
					setplain(d, "enumerable", mkbool(0));
					setplain(d, "configurable", mkbool(0));
					return mkobj(d);
				}
				ai := arrayname(kn);
				if(ai >= 0 && ao.takind != 0){
					if(tacanon(kn) <= 0 || ai >= ao.nelem ||
					   tasetok(ao, ai) == 0)
						return mkundef();
					setplain(d, "value", taelem(ao, ai));
					setplain(d, "writable", mkbool(1));
					setplain(d, "enumerable", mkbool(1));
					setplain(d, "configurable", mkbool(1));
					return mkobj(d);
				}
				if(ai >= 0){
					if(hasplain(ao, holekey(ai)) || ai >= ao.nelem)
						return mkundef();
					ek := elemkey(ai);
					if(hasplain(ao, ek)){
						ev := getplain(ao, ek);
						fl := pfget(ao, ek);
						if(ev.tag == JsRead->VOBJ &&
						   ev.o.nkind == OK_ACCESSOR){
							setplain(d, "get", ev.o.gfn);
							setplain(d, "set", ev.o.sfn);
						}else{
							setplain(d, "value", ev);
							setplain(d, "writable", mkbool(
								(fl & P_NONWRITE) == 0));
						}
						setplain(d, "enumerable", mkbool(
							(fl & P_NONENUM) == 0));
						setplain(d, "configurable", mkbool(
							(fl & P_NONCONF) == 0));
						return mkobj(d);
					}
					setplain(d, "value", ao.elems[ai]);
					setplain(d, "writable",
						mkbool(ao.frozen != 1));
					setplain(d, "enumerable", mkbool(1));
					setplain(d, "configurable",
						mkbool(ao.frozen == 0));
					return mkobj(d);
				}
				if(hasplain(ao, kn)){
					raw := getplain(ao, kn);
					fl := pfget(ao, kn);
					if(raw.tag == JsRead->VOBJ &&
					   raw.o.nkind == OK_ACCESSOR){
						setplain(d, "get", raw.o.gfn);
						setplain(d, "set", raw.o.sfn);
					}else{
						setplain(d, "value", raw);
						setplain(d, "writable", mkbool(
							(fl & P_NONWRITE) == 0));
					}
					setplain(d, "enumerable", mkbool(
						(fl & P_NONENUM) == 0));
					setplain(d, "configurable", mkbool(
						(fl & P_NONCONF) == 0));
					return mkobj(d);
				}
				return mkundef();
			}
			if(ov.tag == VNATIVE && (objproto == nil ||
			   !hasplain(objproto, kn)) && getprop(ov, kn).tag !=
			   JsRead->VUNDEF && kn != "name" && kn != "length" &&
			   kn != "prototype"){
				setplain(d, "value", getprop(ov, kn));
				setplain(d, "writable",
					mkbool(callable(getprop(ov, kn))));
				setplain(d, "enumerable", mkbool(0));
				setplain(d, "configurable", mkbool(1));
				return mkobj(d);
			}
			if(ov.tag == VNATIVE && nativeprops != nil &&
			   ov.b >= 0 && ov.b < len nativeprops &&
			   nativeprops[ov.b] != nil){
				pv := getplain(nativeprops[ov.b], kn);
				if(pv.tag == JsRead->VOBJ && pv.o.nkind == OK_ACCESSOR){
					setplain(d, "get", pv.o.gfn);
					setplain(d, "set", pv.o.sfn);
					setplain(d, "enumerable", mkbool(0));
					setplain(d, "configurable", mkbool(1));
					return mkobj(d);
				}
				if(pv.tag != JsRead->VUNDEF){
					setplain(d, "value", pv);
					setplain(d, "writable",
						mkbool(callable(pv)));
					setplain(d, "enumerable", mkbool(0));
					setplain(d, "configurable", mkbool(kn != "prototype"));
					return mkobj(d);
				}
			}
			if(ov.tag == JsRead->VFUNC || ov.tag == VNATIVE){
				if(kn != "name" && kn != "length" && kn != "prototype" &&
				   !(ov.tag == JsRead->VFUNC &&
				     getfprop(ov.f, kn).tag != JsRead->VUNDEF))
					return mkundef();
				setplain(d, "value", getprop(ov, kn));
				setplain(d, "writable", mkbool(kn != "name" &&
					kn != "length" && kn != "prototype"));
				setplain(d, "enumerable", mkbool(0));
				setplain(d, "configurable", mkbool(kn != "prototype"));
				return mkobj(d);
			}
			if(o.nkind == OK_BOX && o.pval.tag == JsRead->VSTR){
				if(kn == "length"){
					setplain(d, "value", mkint(len o.pval.s));
					setplain(d, "writable", mkbool(0));
					setplain(d, "enumerable", mkbool(0));
					setplain(d, "configurable", mkbool(0));
					return mkobj(d);
				}
				bi := arrayname(kn);
				if(bi >= 0 && bi < len o.pval.s){
					setplain(d, "value",
						mkstr(o.pval.s[bi:bi+1]));
					setplain(d, "writable", mkbool(0));
					setplain(d, "enumerable", mkbool(1));
					setplain(d, "configurable", mkbool(0));
					return mkobj(d);
				}
			}
			if(o.nkind == OK_BOUND && !hasplain(o, "@@gone_" + kn) &&
			   (kn == "name" || kn == "length")){
				setplain(d, "value", getprop(ov, kn));
				setplain(d, "writable", mkbool(0));
				setplain(d, "enumerable", mkbool(0));
				setplain(d, "configurable", mkbool(1));
				return mkobj(d);
			}
			if(o.nkind == OK_LIST){
				i := arrayname(kn);
				if(kn != "length" && (i < 0 || i >= o.nelem))
					return mkundef();
			}
			raw := getplain(o, kn);
			fl := propflags(o, kn);
			if(len kn >= 2 && kn[0:2] == "@@" &&
			   !(raw.tag == JsRead->VOBJ &&
			     raw.o.nkind == OK_ACCESSOR)){
				setplain(d, "value", getprop(ov, kn));
				setplain(d, "writable",
					mkbool((fl & P_NONWRITE) == 0));
				en := 1;
				if((fl & P_NONENUM) != 0)
					en = 0;
				setplain(d, "enumerable", mkbool(en));
				setplain(d, "configurable",
					mkbool((fl & P_NONCONF) == 0));
				return mkobj(d);
			}
			if(raw.tag == JsRead->VOBJ && raw.o.nkind == OK_ACCESSOR){
				setplain(d, "get", raw.o.gfn);
				setplain(d, "set", raw.o.sfn);
			}else{
				if(o.nkind != OK_LIST && !hasplain(o, kn))
					return mkundef();
				setplain(d, "value", getprop(ov, kn));
				setplain(d, "writable", mkbool((fl & P_NONWRITE) == 0));
			}
			if(isbuiltinproto(o) || (fl & P_NONENUM) != 0)
				setplain(d, "enumerable", mkbool(0));
			else
				setplain(d, "enumerable", mkbool(1));
			setplain(d, "configurable", mkbool((fl & P_NONCONF) == 0));
			return mkobj(d);
		}
		if(id == N_OBJ_DEFPROPS){
			if(ov.tag != JsRead->VOBJ && ov.tag != JsRead->VFUNC &&
			   ov.tag != VNATIVE)
				typethrow("Object.defineProperties called on non-object");
			if(defpropsall(ov, argat(argv, 1)) == 0)
				typethrow("Cannot define property");
			return ov;
		}
		if(id == N_OBJ_FREEZE || id == N_OBJ_SEAL || id == N_OBJ_PREVENT){
			if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_PROXY){
				proxy_prevent(ov);
				if(id != N_OBJ_PREVENT)
					vo := ov.o.pval;
				return ov;
			}
			if(ov.tag == JsRead->VOBJ){
				fo := ov.o;
				j: int;
				if(id == N_OBJ_FREEZE)
					fo.frozen = 1;
				else if(id == N_OBJ_SEAL)
					fo.frozen = 2;
				else
					fo.frozen = 3;
				for(i := 0; i < fo.nprop; i++){
					if(id != N_OBJ_PREVENT)
						fo.props[i].flags = fo.props[i].flags | P_NONCONF;
					if(id == N_OBJ_FREEZE)
						fo.props[i].flags = fo.props[i].flags | P_NONWRITE;
				}
				if(fo.nkind == OK_LIST && id != N_OBJ_PREVENT)
					for(i = 0; i < fo.nelem; i++){
						if(hasplain(fo, holekey(i)))
							continue;
						ek := elemkey(i);
						flags := pfget(fo, ek) | P_NONCONF;
						if(id == N_OBJ_FREEZE)
							flags = flags | P_NONWRITE;
						if(!hasplain(fo, ek))
							setplain(fo, ek, fo.elems[i]);
						pfset(fo, ek, 7, 0);
						for(j = 0; j < fo.nprop; j++)
							if(fo.props[j].name == ek){
								fo.props[j].flags = flags;
								break;
							}
					}
			}
			return ov;
		}
		if(id == N_OBJ_ISEXT){
			if(o.nkind == OK_PROXY)
				return proxy_isext(ov);
			return mkbool(o.frozen == 0);
		}
		if(id == N_OBJ_ISFROZEN)
			return mkbool(o.frozen == 1);
		if(id == N_OBJ_ISSEALED)
			return mkbool(o.frozen != 0 && o.frozen != 3);
		if(id == N_OBJ_ASSIGN){
			if(argv == nil)
				return ov;
			for(k = 1; k < len argv; k++){
				src := argv[k];
				if(src.tag != JsRead->VOBJ)
					continue;
				so := src.o;
				if(so.nkind == OK_LIST){
					for(i = 0; i < so.nelem; i++)
						setindex(ov, mkint(i), so.elems[i]);
				}else
					for(i = 0; i < so.nprop; i++)
						setprop(ov, so.props[i].name, getprop(src, so.props[i].name));
			}
			return ov;
		}
		if(id == N_OBJ_FROMENTRIES){
			no := ref JsRead->Obj;
			no.nkind = OK_PLAIN;
			src := argat(argv, 0);
			if(src.tag == JsRead->VOBJ && src.o.nkind == OK_LIST)
				for(i = 0; i < src.o.nelem; i++){
					pair := src.o.elems[i];
					if(pair.tag == JsRead->VOBJ && pair.o.nkind == OK_LIST &&
					   pair.o.nelem >= 2)
						setplain(no, strval(pair.o.elems[0]), pair.o.elems[1]);
				}
			return mkobj(no);
		}
	}
	if(id == N_OBJ_DEFPROP){
		if(argv == nil || len argv < 3)
			typethrow("Object.defineProperty called on non-object");
		key := propekey(argv[1]);
		dsc := descof(argv[2]);
		if(argv[0].tag == JsRead->VOBJ){
			if(argv[0].o.nkind == OK_PROXY){
				defok = 1;
				proxy_define(argv[0], key, dsc,
					argv[2]);
				if(defok == 0)
					typethrow("proxy defineProperty returned false");
				return argv[0];
			}
			if(argv[0].o.isns != 0){
				if(defnsprop(argv[0].o, key, dsc) == 0)
					typethrow("Cannot define property");
				return argv[0];
			}
			if(defpropobj(argv[0].o, key, dsc) == 0)
				typethrow("Cannot define property");
			return argv[0];
		}
		if(argv[0].tag == JsRead->VFUNC){
			defpropfun(argv[0].f, key, dsc);
			return argv[0];
		}
		if(argv[0].tag == VNATIVE){
			defpropobj(getnatprop(argv[0].b), key, dsc);
			return argv[0];
		}
		typethrow("Object.defineProperty called on non-object");
	}
	if(id == N_OBJECT_CTOR){
		if(argv != nil && len argv >= 1){
			if(argv[0].tag == JsRead->VOBJ)
				return argv[0];
			if(argv[0].tag != JsRead->VUNDEF &&
			   argv[0].tag != JsRead->VNULL)
				return mkboxprim(argv[0]);
		}
		o := ref JsRead->Obj;
		o.nkind = OK_PLAIN;
		return mkobj(o);
	}
	if(id == N_ARRAY_CTOR){
		o := ref JsRead->Obj;
		o.nkind = OK_LIST;
		sp0 := subproto();
		if(sp0 != nil)
			o.proto = sp0;
		if(argv != nil && len argv == 1 && argv[0].tag == JsRead->VINT){
			n := argv[0].b;
			if(n < 0 || n > 1000000)
				errthrow(E_RANGE, "Invalid array length");
			o.nelem = n;
			o.elems = array[n] of JsRead->V;
			for(i := 0; i < n; i++){
				o.elems[i] = mkundef();
				setplain(o, holekey(i), mkbool(1));
			}
		}else if(argv != nil && len argv > 0){
			o.nelem = len argv;
			o.elems = array[len argv] of JsRead->V;
			for(j := 0; j < len argv; j++)
				o.elems[j] = argv[j];
		}
		return mkobj(o);
	}
	if(id == N_ARR_ISARRAY){
		if(argv != nil && len argv >= 1 && argv[0].tag == JsRead->VOBJ &&
		   argv[0].o.nkind == OK_LIST && argv[0].o.takind == 0)
			return mkbool(1);
		return mkbool(0);
	}
	if(id == N_EVAL || id == N_DIRECTEVAL){
		if(argv == nil || len argv < 1)
			return mkundef();
		if(argv[0].tag != JsRead->VSTR)
			return argv[0];
		mode := 0;
		if(id == N_DIRECTEVAL)
			mode = 1;
		rv := doeval(g, rr, argv[0].s, mode, recv);
		return rv;
	}
	if(id == N_DYNGET){
		nm := "";
		if(argv != nil && len argv >= 1)
			nm = propekey(argv[0]);
		idx := dynfind(evalparent, nm);
		if(idx >= 0){
			if(idx < evalparent.f.nargs)
				return argget(evalparent, idx);
			return locget(evalparent, idx);
		}
		gi := find(g, nm);
		if(gi < 0){
			throwval = mkerr(E_REF, nm + " is not defined");
			raise "js: throw";
		}
		return g.vals[gi];
	}
	if(id == N_DYNSET || id == N_DYNDEF){
		nm := "";
		v := mkundef();
		if(argv != nil && len argv >= 1)
			nm = propekey(argv[0]);
		if(argv != nil && len argv >= 2)
			v = argv[1];
		idx := dynfind(evalparent, nm);
		if(idx >= 0){
			if(idx < evalparent.f.nargs)
				argset(evalparent, idx, v);
			else
				locset(evalparent, idx, v);
		}else{
			if(id == N_DYNSET && dynstrict != 0 && find(g, nm) < 0){
				throwval = mkerr(E_REF, nm + " is not defined");
				raise "js: throw";
			}
			setg(g, nm, v);
		}
		return v;
	}
	if(id == N_STR_FROMCHAR){
		n := 0;
		if(argv != nil)
			n = len argv;
		buf := array[n * 3] of byte;
		k := 0;
		if(argv != nil)
			for(i := 0; i < len argv; i++){
				c := int numval(argv[i]) & 16rFFFF;
				if(c < 128)
					buf[k++] = byte c;
				else{
					buf[k++] = byte (16rC0 | (c >> 6));
					buf[k++] = byte (16r80 | (c & 16r3F));
				}
			}
		return mkstr(string buf[0:k]);
	}
	if(id == N_MATH_FROUND){
		x := numval(toprim(g, rr, argat(argv, 0), "number"));
		if(mt == nil)
			return mkreal(x);
		b9 := array[4] of byte;
		xs9 := array[1] of real;
		xs9[0] = x;
		mt->export_real32(b9, xs9);
		rs9 := array[1] of real;
		mt->import_real32(b9, rs9);
		return mkreal(rs9[0]);
	}
	if(id == N_MATH_F16ROUND){
		x := numval(toprim(g, rr, argat(argv, 0), "number"));
		if(isnanx(x) || isinfx(x) || x == 0.0)
			return mkreal(x);
		sg: real = 1.0;
		if(x < 0.0){
			sg = -1.0;
			x = -x;
		}
		if(x > 65504.0)
			return mkreal(sg * infval());
		e := 0;
		m := x;
		while(m >= 2.0){
			m /= 2.0;
			e++;
		}
		while(m < 1.0){
			m *= 2.0;
			e--;
		}
		f: real;
		if(e < -14){
			# subnormal: quantum is 2^-24
			y := x * 16777216.0;
			f = mt->floor(y);
			fr := y - f;
			if(fr > 0.5 || (fr == 0.5 && mt->floor(f / 2.0) * 2.0 != f))
				f += 1.0;
			if(f == 0.0)
				return mkreal(0.0);
			return mkreal(sg * (f / 16777216.0));
		}
		y := m * 1024.0;
		f = mt->floor(y);
		fr := y - f;
		if(fr > 0.5 || (fr == 0.5 && mt->floor(f / 2.0) * 2.0 != f))
			f += 1.0;
		if(f >= 2048.0){
			f = 1024.0;
			e++;
		}
		if(e > 15)
			return mkreal(sg * infval());
		rv9 := f / 1024.0;
		if(e > 0)
			for(k9 := 0; k9 < e; k9++)
				rv9 *= 2.0;
		else
			for(k9 = 0; k9 < -e; k9++)
				rv9 /= 2.0;
		return mkreal(sg * rv9);
	}
	if(id == N_MATH_RANDOM){
		mrandnext();
		return mkreal(mrandval());
	}
	if(id == N_MATH_SUMPRECISE){
		xv := argat(argv, 0);
		acc9 := 0.0;
		if(xv.tag == JsRead->VOBJ && xv.o.nkind == OK_LIST){
			for(i9 := 0; i9 < xv.o.nelem; i9++)
				acc9 += numval(xv.o.elems[i9]);
		}else if(xv.tag == JsRead->VSTR){
			return mkreal(0.0);
		}else if(xv.tag == JsRead->VOBJ){
			iv9 := getprop(xv, "@@iterator");
			if(iv9.tag != JsRead->VFUNC &&
			   iv9.tag != VNATIVE)
				typethrow("not iterable");
			it9 := callv(g, rr, iv9, xv, nil);
			nv9 := getprop(it9, "next");
			for(;;){
				rs9b := callv(g, rr, nv9, it9, nil);
				if(truthy(getprop(rs9b, "done")))
					break;
				acc9 += numval(getprop(rs9b, "value"));
			}
		}else
			typethrow("not iterable");
		return mkreal(acc9);
	}
	if(id >= N_MATH_SIN && id <= N_MATH_ATANH){
		x := numval(toprim(g, rr, argat(argv, 0), "number"));
		y := 0.0;
		if(argv != nil && len argv >= 2)
			y = numval(toprim(g, rr, argv[1], "number"));
		if(mt == nil)
			typethrow("Math library not available");
		case id {
		N_MATH_SIN => return mkreal(mt->sin(x));
		N_MATH_COS => return mkreal(mt->cos(x));
		N_MATH_TAN => return mkreal(mt->tan(x));
		N_MATH_ASIN => return mkreal(mt->asin(x));
		N_MATH_ACOS => return mkreal(mt->acos(x));
		N_MATH_ATAN => return mkreal(mt->atan(x));
		N_MATH_ATAN2 => return mkreal(mt->atan2(x, y));
		N_MATH_EXP => return mkreal(mt->exp(x));
		N_MATH_LOG => return mkreal(mt->log(x));
		N_MATH_LOG2 => return mkreal(mt->log(x) / mt->log(2.0));
		N_MATH_LOG10 => return mkreal(mt->log10(x));
		N_MATH_CBRT => return mkreal(mt->cbrt(x));
		N_MATH_HYPOT => return mkreal(mt->hypot(x, y));
		N_MATH_EXPM1 => return mkreal(mt->expm1(x));
		N_MATH_LOG1P => return mkreal(mt->log1p(x));
		N_MATH_SINH => return mkreal(mt->sinh(x));
		N_MATH_COSH => return mkreal(mt->cosh(x));
		N_MATH_TANH => return mkreal(mt->tanh(x));
		N_MATH_ASINH => return mkreal(mt->asinh(x));
		N_MATH_ACOSH => return mkreal(mt->acosh(x));
		N_MATH_ATANH => return mkreal(mt->atanh(x));
		N_MATH_TRUNC =>
			if(isnanx(x) || isinfx(x))
				return mkreal(x);
			n8 := int x;
			if(real n8 > x)
				n8--;
			if(real n8 < x)
				n8++;
			return mkreal(real n8);
		N_MATH_SIGN =>
			if(isnanx(x))
				return mkreal(infval() - infval());
			if(x > 0.0)
				return mkint(1);
			if(x < 0.0)
				return mkint(-1);
			if(x == 0.0)
				return mkreal(x);
			return mkint(1);
		N_MATH_CLZ32 =>
			u8 := int numval(toprim(g, rr,
				argat(argv, 0), "number"));
			c8 := 0;
			if(u8 == 0)
				return mkint(32);
			for(bit := 31; bit >= 0; bit--){
				if((u8 & (1 << bit)) != 0)
					break;
				c8++;
			}
			return mkint(c8);
		N_MATH_IMUL =>
			a8 := int numval(toprim(g, rr,
				argat(argv, 0), "number"));
			b8 := int numval(toprim(g, rr,
				argat(argv, 1), "number"));
			ab8 := big a8;
			if(a8 < 0)
				ab8 = big a8 + big 16r100000000;
			bb8 := big b8;
			if(b8 < 0)
				bb8 = big b8 + big 16r100000000;
			u8b := ab8 * bb8;
			u8b = u8b & big 16rFFFFFFFF;
			r8 := int u8b;
			if(u8b >= big 16r80000000)
				r8 = int (u8b - big 16r100000000);
			return mkint(r8);
		}
	}
	if(id == N_TA_TOB64){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_LIST ||
		   recv.o.takind == 0 || recv.o.takind > TA_UINT8C)
			typethrow("not a Uint8Array");
		url7 := 0;
		omit7 := 0;
		ov7 := argat(argv, 0);
		if(ov7.tag == JsRead->VOBJ){
			av7 := getprop(ov7, "alphabet");
			if(av7.tag == JsRead->VSTR){
				if(av7.s == "base64url")
					url7 = 1;
				else if(av7.s != "base64")
					typethrow("invalid alphabet");
			}
			op7 := getprop(ov7, "omitPadding");
			if(op7.tag != JsRead->VUNDEF)
				omit7 = truthy(op7);
		}
		ch7 := b64chars(url7);
		out7 := "";
		el7 := recv.o.elems;
		n7 := recv.o.nelem;
		for(i7 := 0; i7 < n7; i7 += 3){
			b0 := int numval(el7[i7]) & 255;
			b1 := 0;
			b2 := 0;
			have := 1;
			if(i7 + 1 < n7){
				b1 = int numval(el7[i7+1]) & 255;
				have = 2;
			}
			if(i7 + 2 < n7){
				b2 = int numval(el7[i7+2]) & 255;
				have = 3;
			}
			k1 := b0 >> 2;
			k2 := ((b0 & 3) << 4) | (b1 >> 4);
			k3 := ((b1 & 15) << 2) | (b2 >> 6);
			k4 := b2 & 63;
			out7 += ch7[k1:k1+1];
			out7 += ch7[k2:k2+1];
			if(have == 3){
				out7 += ch7[k3:k3+1];
				out7 += ch7[k4:k4+1];
			}else if(have == 2){
				out7 += ch7[k3:k3+1];
				if(!omit7)
					out7 += "=";
			}else if(!omit7)
				out7 += "==";
		}
		return mkstr(out7);
	}
	if(id == N_TA_SETFROMB64 || id == N_TA_FROMB64){
		sv7 := symstr(argat(argv, 0));
		url8 := 0;
		chunk8 := "loose";
		ov8 := argat(argv, 1);
		if(ov8.tag == JsRead->VOBJ){
			av8 := getprop(ov8, "alphabet");
			if(av8.tag == JsRead->VSTR){
				if(av8.s == "base64url")
					url8 = 1;
				else if(av8.s != "base64")
					typethrow("invalid alphabet");
			}
			lv8 := getprop(ov8, "lastChunkHandling");
			if(lv8.tag == JsRead->VSTR){
				if(lv8.s == "strict" ||
				   lv8.s == "stop-before-partial")
					chunk8 = lv8.s;
				else if(lv8.s != "loose")
					typethrow("invalid lastChunkHandling");
			}
		}
		(bytes8, read8) := b64decode(sv7, url8, chunk8);
		if(id == N_TA_FROMB64){
			no8 := newtyped(TA_UINT8, len bytes8);
			for(i8 := 0; i8 < len bytes8; i8++)
				no8.elems[i8] = mkint(bytes8[i8]);
			return mkobj(no8);
		}
		if(recv.tag != JsRead->VOBJ ||
		   recv.o.nkind != OK_LIST || recv.o.takind == 0 ||
		   recv.o.takind > TA_UINT8C)
			typethrow("not a Uint8Array");
		n8 := len bytes8;
		if(n8 > recv.o.nelem)
			n8 = recv.o.nelem;
		for(i8b := 0; i8b < n8; i8b++)
			recv.o.elems[i8b] = mkint(bytes8[i8b]);
		tasynco(recv.o);
		res8 := ref JsRead->Obj;
		res8.nkind = OK_PLAIN;
		setplain(res8, "read", mkint(read8));
		setplain(res8, "written", mkint(n8));
		return mkobj(res8);
	}
	if(id == N_TA_TOHEX){
		if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_LIST ||
		   recv.o.takind == 0 || recv.o.takind > TA_UINT8C)
			typethrow("not a Uint8Array");
		hexh := "0123456789abcdef";
		hout := "";
		for(i := 0; i < recv.o.nelem; i++){
			b := int numval(recv.o.elems[i]) & 255;
			hout += hexh[b/16:b/16+1] +
				hexh[b%16:b%16+1];
		}
		return mkstr(hout);
	}
	if(id == N_TA_SETFROMHEX || id == N_TA_FROMHEX){
		hv := symstr(argat(argv, 0));
		if(len hv % 2 != 0)
			errthrow(E_SYNTAX, "odd hex string");
		hh := array[len hv / 2] of int;
		for(i := 0; i < len hv; i += 2){
			hi5 := hexdig(int hv[i]);
			lo5 := hexdig(int hv[i+1]);
			if(hi5 < 0 || lo5 < 0)
				errthrow(E_SYNTAX, "invalid hex");
			hh[i/2] = hi5 * 16 + lo5;
		}
		if(id == N_TA_FROMHEX){
			no5 := newtyped(TA_UINT8, len hh);
			for(i = 0; i < len hh; i++)
				no5.elems[i] = mkint(hh[i]);
			return mkobj(no5);
		}
		if(recv.tag != JsRead->VOBJ ||
		   recv.o.nkind != OK_LIST || recv.o.takind == 0 ||
		   recv.o.takind > TA_UINT8C)
			typethrow("not a Uint8Array");
		n5 := len hh;
		if(n5 > recv.o.nelem)
			n5 = recv.o.nelem;
		for(i = 0; i < n5; i++)
			recv.o.elems[i] = mkint(hh[i]);
		tasynco(recv.o);
		res5 := ref JsRead->Obj;
		res5.nkind = OK_PLAIN;
		setplain(res5, "read", mkint(len hv));
		setplain(res5, "written", mkint(n5));
		return mkobj(res5);
	}
	if(id == N_BIGINT_TOSTRING){
		if(recv.tag != JsRead->VBIG)
			typethrow("not a BigInt");
		rd := 10;
		if(argv != nil && len argv >= 1 &&
		   argv[0].tag != JsRead->VUNDEF)
			rd = int numval(toprim(g, rr, argv[0], "number"));
		if(rd < 2 || rd > 36)
			errthrow(E_RANGE, "radix out of range");
		if(recv.g != nil && recv.g.w != 0){
			if(rd == 10)
				return mkstr(wbstr(recv.g));
			return mkstr(bigtostr(wbtrunc(recv.g), rd));
		}
		return mkstr(bigtostr(recv.bigv, rd));
	}
	if(id == N_STR_ITER){
		o5 := ref JsRead->Obj;
		o5.nkind = OK_ITER;
		o5.boxed = strval(toprim(g, rr, recv, "string"));
		o5.etype = 30;
		o5.off = 0;
		return mkobj(o5);
	}
	if(id == N_NUM_TOFIXED || id == N_NUM_TOEXP || id == N_NUM_TOPREC){
		x := numval(recv);
		d := 0;
		have := 0;
		if(argv != nil && len argv >= 1 &&
		   argv[0].tag != JsRead->VUNDEF){
			d = int numval(toprim(g, rr, argv[0], "number"));
			have = 1;
		}
		if(isnanx(x))
			return mkstr("NaN");
		if(isinfx(x)){
			if(x > 0.0)
				return mkstr("Infinity");
			return mkstr("-Infinity");
		}
		if(id == N_NUM_TOFIXED){
			if(d < 0 || d > 100)
				errthrow(E_RANGE, "toFixed digits out of range");
			return mkstr(sys->sprint("%.*f", d, x));
		}
		if(d < 1 || d > 100)
			errthrow(E_RANGE, "precision out of range");
		if(id == N_NUM_TOEXP)
			return mkstr(sys->sprint("%.*e", d - 1, x));
		if(!have)
			return mkstr(sys->sprint("%g", x));
		return mkstr(sys->sprint("%.*g", d, x));
	}
	if(id == N_NUM_ISINTEGER || id == N_NUM_ISSAFE){
		ov := argat(argv, 0);
		if(ov.tag != JsRead->VINT && ov.tag != JsRead->VREAL)
			return mkbool(0);
		x := numval(ov);
		if(isnanx(x) || isinfx(x))
			return mkbool(0);
		if(mt == nil || x != mt->floor(x))
			return mkbool(0);
		if(id == N_NUM_ISSAFE && mt->fabs(x) > 9007199254740991.0)
			return mkbool(0);
		return mkbool(1);
	}
	if(id == N_NUM_ISNAN || id == N_NUM_ISFINITE){
		x := 0.0;
		if(argv != nil && len argv >= 1 && argv[0].tag != JsRead->VSTR){
			ov := argv[0];
			if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_BOX)
				ov = ov.o.pval;
			if(ov.tag == JsRead->VUNDEF || ov.tag == JsRead->VNULL ||
			   (ov.tag == JsRead->VOBJ))
				return mkbool(0);
			x = numval(ov);
		}else if(argv != nil && len argv >= 1 && argv[0].tag == JsRead->VSTR)
			return mkbool(0);
		if(id == N_NUM_ISNAN)
			return mkbool(isnanx(x));
		return mkbool(!isnanx(x) && x > -infval() && x < infval());
	}
	if(id == N_NUM_TOSTRING)
		id = N_TOSTRING;
	if(id == N_TOSTRING || id == N_VALUEOF){
		if(id == N_TOSTRING && recv.tag == JsRead->VOBJ &&
		   recv.o.nkind == OK_PROXY){
			pv := recv.o.pval;
			if(!(pv.tag == JsRead->VFUNC || pv.tag == VNATIVE ||
			   (pv.tag == JsRead->VOBJ && pv.o.nkind == OK_BOUND)))
				typethrow("not a function");
		}
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_BOX){
			if(id == N_VALUEOF)
				return recv.o.pval;
			if(id == N_TOSTRING && argv != nil && len argv >= 1 &&
			   (recv.o.pval.tag == JsRead->VINT ||
			    recv.o.pval.tag == JsRead->VREAL)){
				rd := int numval(toprim(g, rr, argv[0],
					"number"));
				if(rd < 2 || rd > 36)
					errthrow(E_RANGE, "radix out of range");
				if(rd != 10){
					nv2 := recv.o.pval;
					if(nv2.tag == JsRead->VREAL){
						if(isnanx(nv2.r) ||
						   isinfx(nv2.r))
							return mkstr(strval(nv2));
						if(real int nv2.r != nv2.r)
							return mkstr(strval(nv2));
					}
					return mkstr(inttostr(int numval(nv2),
						rd));
				}
			}
			return mkstr(strval(recv.o.pval));
		}
		if(id == N_TOSTRING && (recv.tag == JsRead->VINT ||
		   recv.tag == JsRead->VREAL) && argv != nil &&
		   len argv >= 1){
			rd := int numval(toprim(g, rr, argv[0], "number"));
			if(rd < 2 || rd > 36)
				errthrow(E_RANGE, "radix out of range");
			if(rd != 10){
				if(recv.tag == JsRead->VREAL){
					if(isnanx(recv.r) || isinfx(recv.r) ||
					   real int recv.r != recv.r)
						return mkstr(strval(recv));
				}
				return mkstr(inttostr(int numval(recv), rd));
			}
		}
		if(id == N_VALUEOF)
			return recv;
		if(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST)
			return mkstr(joinarray(recv.o, ","));
		return mkstr(strval(recv));
	}
	if(id == N_ISNAN){
		if(argv == nil || len argv < 1)
			return mkbool(0);
		x := mathv(argv[0]);
		return mkbool(isnanx(x));
	}
	if(id >= N_ERROR && id <= N_URIERROR){
		cls := E_ERROR;
		if(id == N_TYPEERROR)
			cls = E_TYPE;
		if(id == N_RANGEERROR)
			cls = E_RANGE;
		if(id == N_REFERROR)
			cls = E_REF;
		if(id == N_SYNTAXERROR)
			cls = E_SYNTAX;
		if(id == N_EVALERROR)
			cls = E_EVAL;
		if(id == N_URIERROR)
			cls = E_URI;
		msg := "";
		if(argv != nil && len argv >= 1)
			msg = strval(argv[0]);
		ev := mkerr(cls, msg);
		if(argv != nil && len argv >= 2 &&
		   argv[1].tag == JsRead->VOBJ &&
		   hasplain(argv[1].o, "cause"))
			setplain(ev.o, "cause",
				getplain(argv[1].o, "cause"));
		spe := subproto();
		if(spe != nil && ev.tag == JsRead->VOBJ)
			ev.o.proto = spe;
		return ev;
	}
	if(id == N_ERROR_CTOR){
		msg := "";
		if(argv != nil && len argv >= 1)
			msg = strval(argv[0]);
		return mkerr(E_TEST, msg);
	}
	if(id == N_GC)
		return mkundef();
	if(id == N_REGEX_SYM_MATCH || id == N_REGEX_SYM_REPLACE ||
	   id == N_REGEX_SYM_SEARCH || id == N_REGEX_SYM_SPLIT ||
	   id == N_REGEX_SYM_MATCHALL){
		# these methods are generic: any object is accepted, RegExpExec
		# decides whether the receiver can actually match
		if(recv.tag != JsRead->VOBJ && recv.tag != JsRead->VFUNC &&
		   recv.tag != VNATIVE)
			typethrow("not an object");
	}
	if(id == N_REGEX_SYM_MATCH){
		sx := strval(toprim(g, rr, argat(argv, 0), "string"));
		glob := truthy(getprop(recv, "global"));
		if(!glob){
			ex := getprop(recv, "exec");
			one := array[1] of JsRead->V;
			one[0] = mkstr(sx);
			if(ex.tag == JsRead->VFUNC || ex.tag == VNATIVE ||
			   (ex.tag == JsRead->VOBJ &&
			    (ex.o.nkind == OK_BOUND ||
			     ex.o.nkind == OK_PROXY))){
				res := callv(g, rr, ex, recv, one);
				if(res.tag != JsRead->VOBJ &&
				   res.tag != JsRead->VNULL)
					typethrow("exec result is not an object");
				if(res.tag == JsRead->VOBJ &&
				   res.o.nkind == OK_SYMBOL)
					typethrow("exec result is not an object");
				return res;
			}
			return native(N_REGEX_EXEC, g, rr, recv, one);
		}
		# global: collect matches through RegExpExec
		lv := getprop(recv, "lastIndex");
		li := 0;
		if(lv.tag == JsRead->VINT)
			li = lv.b;
		else if(lv.tag == JsRead->VREAL){
			r9 := lv.r;
			if(r9 > 0.0)
				li = int r9;
		}
		if(li < 0)
			li = 0;
		setprop(recv, "lastIndex", mkint(0));
		out9 := newlist();
		n9 := 0;
		for(;;){
			ex9 := getprop(recv, "exec");
			one9 := array[1] of JsRead->V;
			one9[0] = mkstr(sx);
			res9: JsRead->V;
			if(ex9.tag == JsRead->VFUNC || ex9.tag == VNATIVE ||
			   (ex9.tag == JsRead->VOBJ &&
			    (ex9.o.nkind == OK_BOUND ||
			     ex9.o.nkind == OK_PROXY))){
				res9 = callv(g, rr, ex9, recv, one9);
				if(res9.tag != JsRead->VOBJ &&
				   res9.tag != JsRead->VNULL)
					typethrow("exec result is not an object");
				if(res9.tag == JsRead->VOBJ &&
				   res9.o.nkind == OK_SYMBOL)
					typethrow("exec result is not an object");
			}else
				res9 = native(N_REGEX_EXEC, g, rr, recv, one9);
			if(res9.tag == JsRead->VNULL)
				break;
			msv := getprop(res9, "0");
			ms := strval(msv);
			listpush(out9, mkstr(ms));
			n9++;
			if(n9 > len sx + 1)
				break;
			if(ms == ""){
				cur9 := getprop(recv, "lastIndex");
				ci9 := 0;
				if(cur9.tag == JsRead->VINT)
					ci9 = cur9.b;
				ci9++;
				setprop(recv, "lastIndex", mkint(ci9));
			}
		}
		if(n9 == 0)
			return mknull();
		return mkobj(out9);
	}
	if(id == N_REGEX_SYM_REPLACE){
		sx5 := strval(toprim(g, rr, argat(argv, 0), "string"));
		repl5 := argat(argv, 1);
		return mkstr(rxreplaceg(g, rr, recv, sx5, repl5));
	}
	if(id == N_REGEX_SYM_SEARCH){
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("not an object");
		sx := strval(toprim(g, rr, argat(argv, 0), "string"));
		prev := getprop(recv, "lastIndex");
		if(!(prev.tag == JsRead->VINT && prev.b == 0)){
			if(recv.tag == JsRead->VOBJ &&
			   hasplain(recv.o, "lastIndex")){
				pvl := getplain(recv.o, "lastIndex");
				if(pvl.tag == JsRead->VOBJ &&
				   pvl.o.nkind == OK_ACCESSOR &&
				   !(pvl.o.sfn.tag == JsRead->VFUNC ||
				     pvl.o.sfn.tag == VNATIVE))
					typethrow("lastIndex is not writable");
			}else if(recv.tag == JsRead->VOBJ &&
			         (pfget(recv.o, "lastIndex") &
			          P_NONWRITE) != 0)
				typethrow("lastIndex is not writable");
			setprop(recv, "lastIndex", mkint(0));
		}
		ex := getprop(recv, "exec");
		res: JsRead->V;
		res = mknull();
		if(ex.tag == JsRead->VFUNC || ex.tag == VNATIVE ||
		   (ex.tag == JsRead->VOBJ &&
		    (ex.o.nkind == OK_BOUND || ex.o.nkind == OK_PROXY))){
			one := array[1] of JsRead->V;
			one[0] = mkstr(sx);
			res = callv(g, rr, ex, recv, one);
			if(res.tag != JsRead->VOBJ &&
			   res.tag != JsRead->VNULL)
				typethrow("exec result is not an object");
			if(res.tag == JsRead->VOBJ &&
			   res.o.nkind == OK_SYMBOL)
				typethrow("exec result is not an object");
		}else{
			one := array[1] of JsRead->V;
			one[0] = mkstr(sx);
			res = native(N_REGEX_EXEC, g, rr, recv, one);
		}
		cur := getprop(recv, "lastIndex");
		if(sameval(cur, prev) == 0){
			if(recv.tag == JsRead->VOBJ &&
			   hasplain(recv.o, "lastIndex")){
				pv2 := getplain(recv.o, "lastIndex");
				if(pv2.tag == JsRead->VOBJ &&
				   pv2.o.nkind == OK_ACCESSOR &&
				   !(pv2.o.sfn.tag == JsRead->VFUNC ||
				     pv2.o.sfn.tag == VNATIVE))
					typethrow("lastIndex is not writable");
				if((pfget(recv.o, "lastIndex") &
				    P_NONWRITE) != 0)
					typethrow("lastIndex is not writable");
			}
			setprop(recv, "lastIndex", prev);
		}
		if(res.tag == JsRead->VNULL)
			return mkint(-1);
		return getprop(res, "index");
	}
	if(id == N_REGEX_SYM_SPLIT){
		sx := strval(toprim(g, rr, argat(argv, 0), "string"));
		lim := 2147483647;
		lv := argat(argv, 1);
		if(lv.tag != JsRead->VUNDEF){
			lim = tointarg(lv, 2147483647);
			if(lim < 0)
				lim = 2147483647;
		}
		if(rxfastok(recv)){
			res9 := rxsplit(sx, recv);
			if(res9.nelem > lim)
				res9.nelem = lim;
			return mkobj(res9);
		}
		return mkobj(rxsplitg(g, rr, recv, sx, lim));
	}
	if(id == N_REGEX_SYM_MATCHALL){
		if(rxfastok(recv))
			return native(N_STR_MATCHALL, g, rr, argat(argv, 0),
				array[1] of {* => recv});
		sxm := strval(toprim(g, rr, argat(argv, 0), "string"));
		tm := rxmatchallg(g, rr, recv, sxm, 0);
		io := ref JsRead->Obj;
		io.nkind = OK_ITER;
		io.pval = mkobj(tm);
		io.elems = tm.elems;
		io.nelem = tm.nelem;
		io.etype = 0;
		io.off = 0;
		return mkobj(io);
	}
	if(id == N_ENCODEURI || id == N_ENCODECOMP){
		if(id == N_ENCODEURI)
			return mkstr(urienc(strval(argat(argv, 0)), 0));
		return mkstr(urienc(strval(argat(argv, 0)), 1));
	}
	if(id == N_DECODEURI || id == N_DECODECOMP){
		if(id == N_DECODEURI)
			return mkstr(uridec(strval(argat(argv, 0)), 0));
		return mkstr(uridec(strval(argat(argv, 0)), 1));
	}
	if(id == N_GISFINITE || id == N_GISNAN){
		x := numval(toprim(g, rr, argat(argv, 0), "number"));
		if(id == N_GISNAN)
			return mkbool(isnanx(x));
		return mkbool(!isnanx(x) && !isinfx(x));
	}
	if(id == N_ESCAPE){
		ex := strval(argat(argv, 0));
		hex := "0123456789ABCDEF";
		out := "";
		for(i := 0; i < len ex; i++){
			c := ex[i];
			if((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
			   (c >= '0' && c <= '9') || c == '@' || c == '*' ||
			   c == '_' || c == '+' || c == '-' || c == '.' || c == '/')
				out += ex[i:i+1];
			else if(int c < 256)
				out += "%" + hex[int c / 16:int c / 16 + 1] +
					hex[int c % 16:int c % 16 + 1];
			else
				out += "%u" + hex[int c / 4096:int c / 4096 + 1] +
					hex[(int c / 256) % 16:(int c / 256) % 16 + 1] +
					hex[(int c / 16) % 16:(int c / 16) % 16 + 1] +
					hex[int c % 16:int c % 16 + 1];
		}
		return mkstr(out);
	}
	if(id == N_UNESCAPE){
		ux := strval(argat(argv, 0));
		out2 := "";
		for(i := 0; i < len ux; i++){
			if(ux[i] == '%' && i + 5 < len ux && ux[i+1] == 'u'){
				hi := hexval(ux[i+2:i+4]);
				lo := hexval(ux[i+4:i+6]);
				if(hi >= 0 && lo >= 0){
					out2 += sys->sprint("%c", hi * 256 + lo);
					i += 5;
					continue;
				}
			}
			if(ux[i] == '%' && i + 2 < len ux){
				hi := hexval(ux[i+1:i+2]);
				lo := hexval(ux[i+2:i+3]);
				if(hi >= 0 && lo >= 0){
					out2 += sys->sprint("%c", hi * 16 + lo);
					i += 2;
					continue;
				}
			}
			out2 += ux[i:i+1];
		}
		return mkstr(out2);
	}
	if(id == N_DETACH){
		av := argat(argv, 0);
		if(av.tag != JsRead->VOBJ || av.o.nkind != OK_ABUF)
			typethrow("detachArrayBuffer requires an ArrayBuffer");
		av.o.tstr = "detached";
		av.o.off = 0;
		return mkundef();
	}
	if(id == N_EVALSCRIPT){
		return native(N_EVAL, g, rr, mkundef(),
			array[1] of {* => argat(argv, 0)});
	}
	if(id == N_CREATEREALM){
		ro := ref JsRead->Obj;
		ro.nkind = OK_PLAIN;
		setplain(ro, "global", mkobj(gobjref()));
		setplain(ro, "evalScript", mkn(N_EVALSCRIPT, "evalScript"));
		setplain(ro, "detachArrayBuffer", mkn(N_DETACH, "detachArrayBuffer"));
		setplain(ro, "gc", mkn(N_GC, "gc"));
		setplain(ro, "createRealm", mkn(N_CREATEREALM, "createRealm"));
		return mkobj(ro);
	}
	if(id == N_ABORT || id == N_DONOTEVAL){
		msg := "";
		if(argv != nil && len argv >= 1)
			msg = strval(argv[0]);
		if(id == N_DONOTEVAL)
			msg = "$DONOTEVALUATE: " + msg;
		throwval = mkstr(msg);
		raise "test: " + msg;
	}
	if(id == N_PARSEINT){
		t := trim(strval(argv[0]));
		radix := 10;
		if(argv != nil && len argv >= 2)
			radix = tointarg(argv[1], 10);
		sign := 1;
		i := 0;
		if(len t > 0 && (t[0] == '-' || t[0] == '+')){
			if(t[0] == '-')
				sign = -1;
			i = 1;
		}
		if(radix == 16 && i + 1 < len t && t[i] == '0' &&
		   (t[i+1] == 'x' || t[i+1] == 'X'))
			i += 2;
		n := 0;
		for(; i < len t; i++){
			c := int t[i];
			d := -1;
			if(c >= '0' && c <= '9')
				d = c - '0';
			else if(c >= 'a' && c <= 'f')
				d = c - 'a' + 10;
			else if(c >= 'A' && c <= 'F')
				d = c - 'A' + 10;
			if(d < 0 || d >= radix)
				break;
			n = n * radix + d;
		}
		return mkint(sign * n);
	}
	if(id == N_PARSEFLOAT){
		if(argv == nil || len argv < 1)
			return mkreal(nanval());
		t := trim(strval(argv[0]));
		i := 0;
		sign := 1.0;
		if(len t > 0 && (t[0] == '-' || t[0] == '+')){
			if(t[0] == '-')
				sign = -1.0;
			i = 1;
		}
		x := 0.0;
		seen := 0;
		for(; i < len t && t[i] >= '0' && t[i] <= '9'; i++){
			x = x * 10.0 + real (int t[i] - '0');
			seen = 1;
		}
		if(i < len t && t[i] == '.'){
			i++;
			scale := 0.1;
			for(; i < len t && t[i] >= '0' && t[i] <= '9'; i++){
				x += real (int t[i] - '0') * scale;
				scale = scale / 10.0;
				seen = 1;
			}
		}
		if(!seen)
			return mkreal(0.0);
		return mkreal(sign * x);
	}
	if(id == N_OBJ_KEYS){
		o := ref JsRead->Obj;
		o.nkind = OK_LIST;
		if(argv != nil && len argv >= 1 && argv[0].tag == JsRead->VOBJ){
			src := argv[0].o;
			if(src.nkind == OK_LIST){
				o.nelem = src.nelem;
				o.elems = array[src.nelem] of JsRead->V;
				for(i := 0; i < src.nelem; i++)
					o.elems[i] = mkstr(sys->sprint("%d", i));
			}else{
				n := 0;
				for(i := 0; i < src.nprop; i++){
					nm := src.props[i].name;
					if((src.props[i].flags & 1) == 0 &&
					   !(len nm >= 2 && nm[0:2] == "@@"))
						n++;
				}
				o.elems = array[n] of JsRead->V;
				n = 0;
				for(i = 0; i < src.nprop; i++){
					nm := src.props[i].name;
					if((src.props[i].flags & 1) == 0 &&
					   !(len nm >= 2 && nm[0:2] == "@@")){
						o.elems[n] = mkstr(nm);
						n++;
					}
				}
				o.nelem = n;
			}
		}
		return mkobj(o);
	}
	if(id == N_JSON_STRINGIFY){
		if(argv == nil || len argv < 1)
			return mkundef();
		js_repl = mkundef();
		js_gap = "";
		if(len argv >= 2){
			rv := argv[1];
			if(rv.tag == JsRead->VFUNC || rv.tag == VNATIVE ||
			   (rv.tag == JsRead->VOBJ && rv.o.nkind == OK_BOUND)){
				js_repl = rv;
			}else if(rv.tag == JsRead->VOBJ &&
				 rv.o.nkind == OK_LIST){
				# property whitelist: keep only these keys
				wl := newlist();
				for(wi := 0; wi < rv.o.nelem; wi++)
					listpush(wl,
						mkstr(strval(rv.o.elems[wi])));
				js_wl = mkobj(wl);
			}
		}
		if(len argv >= 3){
			sv2 := argv[2];
			if(sv2.tag == JsRead->VINT || sv2.tag == JsRead->VREAL){
				n := truncr(numval(sv2));
				if(n > 10)
					n = 10;
				if(n > 0)
					for(gi := 0; gi < n; gi++)
						js_gap += " ";
			}else if(sv2.tag == JsRead->VSTR){
				g := sv2.s;
				if(len g > 10)
					g = g[0:10];
				js_gap = g;
			}
		}
		r := jsonval(argv[0], "");
		js_wl = mkundef();
		if(r == "")
			return mkundef();
		return mkstr(r);
	}
	if(id == N_JSON_RAWJSON){
		sv := symstr(argat(argv, 0));
		j := ref J;
		j.s = sv;
		j.i = 0;
		j.ok = 1;
		jskip(j);
		kind := 0;
		if(j.i < len j.s){
			c0 := j.s[j.i];
			if(c0 == '"')
				kind = 1;
			else if(c0 == 't' || c0 == 'f' || c0 == 'n')
				kind = 2;
			else if(c0 == '-' || (c0 >= '0' && c0 <= '9'))
				kind = 3;
		}
		if(kind != 1 && kind != 2 && kind != 3)
			errthrow(E_SYNTAX, "invalid raw JSON");
		v0 := jvalue(j);
		jskip(j);
		if(!j.ok || j.i != len j.s)
			errthrow(E_SYNTAX, "invalid raw JSON");
		o := ref JsRead->Obj;
		o.nkind = OK_PLAIN;
		setplain(o, "@@rawjson", mkstr(sv));
		o.frozen = 1;
		return mkobj(o);
	}
	if(id == N_JSON_ISRAWJSON){
		v := argat(argv, 0);
		return mkbool(v.tag == JsRead->VOBJ &&
			hasplain(v.o, "@@rawjson"));
	}
	if(id == N_JSON_PARSE){
		pv0 := argat(argv, 0);
		if(pv0.tag != JsRead->VSTR)
			pv0 = toprim(g, rr, pv0, "string");
		if(pv0.tag == JsRead->VOBJ &&
		   pv0.o.nkind == OK_SYMBOL)
			typethrow("Cannot convert a Symbol to a string");
		j := ref J;
		j.s = strval(pv0);
		j.i = 0;
		j.ok = 1;
		v := jvalue(j);
		jskip(j);
		if(!j.ok || j.i != len j.s)
			errthrow(E_SYNTAX, "Unexpected token in JSON");
		if(argv != nil && len argv >= 2 &&
		   callable(argv[1])){
			holder := ref JsRead->Obj;
			holder.nkind = OK_PLAIN;
			setplain(holder, "", v);
			js_reviver = argv[1];
			v = jsonrevive(mkobj(holder), "");
		}
		return v;
	}
	if(id >= N_MATH_ABS && id <= N_MATH_POW){
		a := 0.0;
		b := 0.0;
		if(argv != nil && len argv >= 1)
			a = mathv(argv[0]);
		if(argv != nil && len argv >= 2)
			b = mathv(argv[1]);
		x: real;
		case id {
		N_MATH_ABS => x = a;
			if(x < 0.0)
				x = -x;
		N_MATH_FLOOR =>
			# Limbo's real->int conversion rounds, so correct it
			n := int a;
			if(real n > a)
				n--;
			x = real n;
		N_MATH_CEIL =>
			n := int a;
			if(real n < a)
				n++;
			x = real n;
		N_MATH_ROUND =>
			x = real int a;
		N_MATH_MAX =>
			if(a > b)
				x = a;
			else
				x = b;
		N_MATH_MIN =>
			if(a < b)
				x = a;
			else
				x = b;
		N_MATH_SQRT => x = a;
			if(x > 0.0){
				y := x;
				for(i := 0; i < 32; i++)
					y = 0.5 * (y + x / y);
				x = y;
			}
		N_MATH_POW =>
			if(mt != nil)
				return mkreal(mt->pow(a, b));
			# integer powers only, for now
			n := int b;
			x = 1.0;
			for(i := 0; i < n; i++)
				x = x * a;
		* => x = a;
		}
		if(x == real int x)
			return mkint(int x);
		rv: JsRead->V;
		rv.tag = JsRead->VREAL;
		rv.r = x;
		return rv;
	}
	if(id >= N_ARR_PUSH && id <= N_ARR_INCLUDES){
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("Array.prototype method called on null or undefined");
		if((id == N_ARR_PUSH || id == N_ARR_POP ||
		    id == N_ARR_SHIFT || id == N_ARR_UNSHIFT ||
		    id == N_ARR_SPLICE) && recv.tag == JsRead->VSTR)
			typethrow("cannot set property on a string");
		tavalidate(recv);
		if(id == N_ARR_SORT && argv != nil && len argv >= 1 &&
		   argv[0].tag != JsRead->VUNDEF && !callable(argv[0]))
			typethrow("comparator is not a function");
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind != OK_LIST && ismut(id))
			return array_mutator(id, recv, argv);
		orig := recv;
		if(recv.tag == JsRead->VOBJ &&
		   recv.o.nkind == OK_LIST &&
		   recv.o.tstr == "@@args")
			recv = mkobj(materialize(recv));
		if((id == N_ARR_MAP || id == N_ARR_FILTER ||
		   id == N_ARR_FOREACH) &&
		   !(recv.tag == JsRead->VOBJ &&
		     recv.o.nkind == OK_LIST))
			numval(toprim(g, rr, getprop(recv, "length"),
				"number"));
		if(id == N_ARR_MAP || id == N_ARR_FILTER ||
		   id == N_ARR_FOREACH)
			needcb(argv);
		if(id == N_ARR_FOREACH &&
		   !(recv.tag == JsRead->VOBJ &&
		     recv.o.nkind == OK_LIST)){
			# live array-like iteration: HasProperty per step
			n0 := alenv(recv);
			for(i := 0; i < n0; i++){
				if(!tapresent(recv, sys->sprint("%d", i)))
					continue;
				three := array[3] of JsRead->V;
				three[0] = getindex(recv, mkint(i));
				three[1] = mkint(i);
				three[2] = recv;
				if(recv.tag != JsRead->VOBJ &&
				   recv.tag != JsRead->VFUNC &&
				   recv.tag != VNATIVE)
					three[2] = mkboxprim(recv);
				callv(g, rr, argat(argv, 0),
					argat(argv, 1), three);
			}
			return mkundef();
		}
		if((id == N_ARR_MAP || id == N_ARR_FILTER) &&
		   !(recv.tag == JsRead->VOBJ &&
		     recv.o.nkind == OK_LIST)){
			lv0 := getprop(recv, "length");
			x0 := numval(toprim(g, rr, lv0, "number"));
			if(isnanx(x0) || x0 < 0.0)
				x0 = 0.0;
			if(isinfx(x0) || x0 > 4294967295.0)
				errthrow(E_RANGE, "Invalid array length");
			if(x0 > 1000000.0)
				x0 = 1000000.0;
			n0 := truncr(x0);
			boxed := recv;
			if(recv.tag != JsRead->VOBJ &&
			   recv.tag != JsRead->VFUNC &&
			   recv.tag != VNATIVE)
				boxed = mkboxprim(recv);
			no0 := mkobj(newlist());
			k0 := 0;
			for(i0 := 0; i0 < n0; i0++){
				if(!tapresent(recv, sys->sprint("%d", i0))){
					if(id == N_ARR_MAP)
						setplain(no0.o,
							holekey(i0),
							mkbool(1));
					continue;
				}
				three := array[3] of JsRead->V;
				three[0] = getindex(recv, mkint(i0));
				three[1] = mkint(i0);
				three[2] = boxed;
				rv0 := callv(g, rr, argat(argv, 0),
					argat(argv, 1), three);
				if(id == N_ARR_MAP)
					cset(no0, i0, rv0);
				else if(truthy(rv0)){
					cset(no0, k0, three[0]);
					k0++;
				}
			}
			if(id == N_ARR_MAP)
				setprop(no0, "length", mkint(n0));
			else
				setprop(no0, "length", mkint(k0));
			return no0;
		}
		if((id == N_ARR_INDEXOF || id == N_ARR_LASTINDEX) &&
		   !(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST)){
			n0 := alenv(recv);
			if(n0 <= 0)
				return mkint(-1);
			tg := argat(argv, 0);
			if(id == N_ARR_INDEXOF){
				st0 := 0;
				if(argv != nil && len argv >= 2)
					st0 = tointarg(argv[1], 0);
				if(st0 < 0)
					st0 += n0;
				if(st0 < 0)
					st0 = 0;
				for(i0 := st0; i0 < n0; i0++){
					if(!tapresent(recv, sys->sprint("%d", i0)))
						continue;
					if(seqzero(getindex(recv, mkint(i0)),
					   tg))
						return mkint(i0);
				}
				return mkint(-1);
			}
			st0 := n0 - 1;
			if(argv != nil && len argv >= 2 &&
			   argv[1].tag != JsRead->VUNDEF){
				st0 = tointarg(argv[1], n0 - 1);
				if(st0 < 0)
					st0 += n0;
				if(st0 >= n0)
					st0 = n0 - 1;
			}
			for(i0 := st0; i0 >= 0; i0--){
				if(!tapresent(recv, sys->sprint("%d", i0)))
					continue;
				if(seqzero(getindex(recv, mkint(i0)), tg))
					return mkint(i0);
			}
			return mkint(-1);
		}
		# map/filter/slice/concat validate via arrspeciescreate below;
		# checking here would read @@species twice
		if(!(recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST)){
			if(recv.tag == JsRead->VBOOL ||
			   recv.tag == JsRead->VINT ||
			   recv.tag == JsRead->VREAL ||
			   recv.tag == JsRead->VBIG){
				recv = mkobj(materialize(
					mkboxprim(recv)));
				orig = mkboxprim(orig);
			}
			else if(arrayreadok(id) && (recv.tag == JsRead->VSTR ||
			   recv.tag == JsRead->VOBJ ||
			   recv.tag == JsRead->VFUNC ||
			   recv.tag == VNATIVE))
				recv = mkobj(materialize(recv));
			else if(recv.tag == JsRead->VSTR &&
			   (id == N_ARR_SORT || id == N_ARR_REVERSE)){
				recv = mkobj(materialize(mkboxprim(recv)));
				orig = mkboxprim(orig);
			}
			else
				return mkundef();
		}
		o := recv.o;
		i: int;
		k: int;
		n: int;
		if((id == N_ARR_PUSH || id == N_ARR_POP ||
		    id == N_ARR_SPLICE) &&
		   recv.tag == JsRead->VOBJ && recv.o.nkind == OK_LIST)
			arrmutcheck(recv);
		case id {
		N_ARR_PUSH =>
			if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_LIST){
				n := alenv(recv);
				for(k = 0; k < len argv; k++)
					setindex(recv, mkint(n + k), argv[k]);
				setprop(recv, "length", mkint(n + len argv));
				return mkint(n + len argv);
			}
			for(k = 0; k < len argv; k++){
				if(arrprotoprop(recv, o.nelem, argv[k]) == 0){
					ensure_len(o, o.nelem + 1);
					o.elems[o.nelem - 1] = argv[k];
				}
			}
			arrmutcheck(recv);
			return mkint(o.nelem);
		N_ARR_POP =>
			if(recv.tag != JsRead->VOBJ || recv.o.nkind != OK_LIST){
				n := alenv(recv);
				if(n == 0){
					setprop(recv, "length", mkint(0));
					return mkundef();
				}
				pv := getindex(recv, mkint(n - 1));
				delprop(recv, mkstr(sys->sprint("%d", n - 1)));
				setprop(recv, "length", mkint(n - 1));
				return pv;
			}
			if(o.nelem == 0){
				arrmutcheck(recv);
				return mkundef();
			}
			v := getindex(recv, mkint(o.nelem - 1));
			arrmutcheck(recv);
			ne := array[o.nelem - 1] of JsRead->V;
			for(i = 0; i < o.nelem - 1; i++)
				ne[i] = o.elems[i];
			o.elems = ne;
			o.nelem--;
			return v;
		N_ARR_JOIN =>
			sep := ",";
			if(argv != nil && len argv >= 1)
				sep = strval(toprim(g, rr, argv[0],
					"string"));
			return mkstr(joinarray(o, sep));
		N_ARR_INDEXOF =>
			target := argat(argv, 0);
			n = o.nelem;
			if(n == 0)
				return mkint(-1);
			st := 0;
			if(argv != nil && len argv >= 2)
				st = tointarg(argv[1], 0);
			if(st < 0)
				st += n;
			if(st < 0)
				st = 0;
			if(recv.tag == JsRead->VOBJ && recv.o.takind != 0 &&
			   recv.o.pval.tag == JsRead->VOBJ &&
			   recv.o.pval.o.nkind == OK_ABUF &&
			   recv.o.pval.o.tstr == "detached")
				return mkint(-1);
			for(i = st; i < n; i++){
				if(!tapresent(recv, sys->sprint("%d", i)))
					continue;
				if(seqzero(getindex(recv, mkint(i)), target))
					return mkint(i);
			}
			return mkint(-1);
		N_ARR_SLICE =>
			lo := 0;
			hi := o.nelem;
			if(argv != nil && len argv >= 1)
				lo = tointarg(argv[0], 0);
			if(argv != nil && len argv >= 2)
				hi = tointarg(argv[1], o.nelem);
			if(lo < 0)
				lo = o.nelem + lo;
			if(hi < 0)
				hi = o.nelem + hi;
			if(lo < 0)
				lo = 0;
			if(hi < 0)
				hi = 0;
			if(hi > o.nelem)
				hi = o.nelem;
			if(hi < lo)
				hi = lo;
			no := arrspeciescreate(orig, hi - lo);
			for(i = lo; i < hi; i++){
				if(!tapresent(recv, sys->sprint("%d", i)))
					continue;
				cdefine(no, i - lo,
					getindex(recv, mkint(i)));
			}
			setprop(no, "length", mkint(hi - lo));
			return no;
		N_ARR_FOREACH =>
			n = o.nelem;
			if(argv != nil && len argv >= 1)
				for(i = 0; i < n; i++){
					if(!tapresent(recv, sys->sprint("%d", i)))
						continue;
					three := array[3] of JsRead->V;
					three[0] = getindex(recv, mkint(i));
					three[1] = mkint(i);
					three[2] = orig;
					callv(g, rr, argat(argv, 0), argat(argv, 1), three);
				}
			return mkundef();
		N_ARR_MAP =>
			n = o.nelem;
			no := arrspeciescreate(orig, n);
			tavalidate(recv);
			for(i = 0; i < n; i++){
				if(!tapresent(recv, sys->sprint("%d", i))){
					if(no.tag == JsRead->VOBJ &&
					   no.o.nkind == OK_LIST)
						setplain(no.o, holekey(i),
							mkbool(1));
					continue;
				}
				three := array[3] of JsRead->V;
				three[0] = getindex(recv, mkint(i));
				three[1] = mkint(i);
				three[2] = orig;
				cdefine(no, i,
					callv(g, rr, argat(argv, 0),
						argat(argv, 1), three));
			}
			setprop(no, "length", mkint(n));
			return no;
		N_ARR_SORT =>
			cmp := mkundef();
			if(argv != nil && len argv >= 1)
				cmp = argv[0];
			if(cmp.tag != JsRead->VUNDEF && !callable(cmp))
				typethrow("comparator is not a function");
			j: int;
			sv := newlist();
			for(i = 0; i < o.nelem; i++){
				if(hasplain(o, holekey(i)))
					continue;
				v0 := o.elems[i];
				if(v0.tag == JsRead->VUNDEF)
					continue;
				listpush(sv, v0);
			}
			for(i = 1; i < sv.nelem; i++){
				v := sv.elems[i];
				j = i - 1;
				while(j >= 0){
					c := 0;
					if(cmp.tag == JsRead->VFUNC){
						two := array[2] of JsRead->V;
						two[0] = sv.elems[j];
						two[1] = v;
						c = int numval(callv(g, rr, cmp,
							mkundef(), two));
					}else
						c = strcmp2(strval(toprim(g,
							rr, sv.elems[j],
							"string")),
							strval(toprim(g, rr, v,
							"string")));
					if(c <= 0)
						break;
					sv.elems[j+1] = sv.elems[j];
					j--;
				}
				sv.elems[j+1] = v;
			}
			for(i = 0; i < o.nelem; i++){
				if(i < sv.nelem){
					o.elems[i] = sv.elems[i];
					delprop(mkobj(o), mkstr(holekey(i)));
				}else{
					o.elems[i] = mkundef();
					setplain(o, holekey(i), mkbool(1));
				}
			}
			tasynco(o);
			return orig;
		N_ARR_REVERSE =>
			j: int;
			for(i = 0; i < o.nelem / 2; i++){
				j = o.nelem - 1 - i;
				v := o.elems[i];
				o.elems[i] = o.elems[j];
				o.elems[j] = v;
			}
			tasynco(o);
			return recv;
		N_ARR_CONCAT =>
			no := arrspeciescreate(orig, 0);
			n = 0;
			if(concatspread(orig)){
				for(i = 0; i < o.nelem; i++){
					cdefine(no, n, o.elems[i]);
					n++;
				}
			}else{
				cdefine(no, 0, orig);
				n = 1;
			}
			if(argv != nil)
				for(k = 0; k < len argv; k++){
					xv2 := argv[k];
					spread := 0;
					if(concatspread(xv2))
						spread = 1;
					if(spread && (xv2.tag == JsRead->VOBJ ||
					   xv2.tag == JsRead->VFUNC)){
						ln := numval(toprim(g, rr,
							getprop(xv2, "length"),
							"number"));
						if(isnanx(ln) || ln < 0.0)
							ln = 0.0;
						li := 0;
						if(ln > 1000000.0)
							li = 1000000;
						else
							li = truncr(ln);
						for(i = 0; i < li; i++){
							if(hasprop(xv2,
							   sys->sprint("%d",
							    i), 0))
								cdefine(no, n,
								 getindex(xv2,
								  mkint(i)));
							else
								cdefine(no, n,
								 mkundef());
							n++;
						}
					}else if(spread &&
					   xv2.tag == JsRead->VSTR){
						for(i = 0; i < len xv2.s; i++){
							cdefine(no, n,
							 mkstr(xv2.s[i:i+1]));
							n++;
						}
					}else{
						cdefine(no, n, xv2);
						n++;
					}
				}
			setprop(no, "length", mkint(n));
			return no;
		N_ARR_INCLUDES =>
			target := argat(argv, 0);
			n = o.nelem;
			st := 0;
			if(argv != nil && len argv >= 2 &&
			   argv[1].tag != JsRead->VUNDEF)
				st = tointarg(argv[1], 0);
			if(st < 0)
				st += n;
			if(st < 0)
				st = 0;
			for(i = st; i < n; i++){
				if(!tapresent(recv, sys->sprint("%d", i)))
					continue;
				if(samezero(getindex(recv, mkint(i)), target))
					return mkbool(1);
			}
			return mkbool(0);
		N_ARR_FILTER =>
			tavalidate(recv);
			n = o.nelem;
			if(o.takind != 0){
				kept := newlist();
				for(i = 0; i < n; i++){
					three := array[3] of JsRead->V;
					three[0] = getindex(recv, mkint(i));
					three[1] = mkint(i);
					three[2] = orig;
					if(truthy(callv(g, rr,
					   argat(argv, 0), argat(argv, 1),
					   three)))
						listpush(kept, three[0]);
				}
				no := arrspeciescreate(orig, kept.nelem);
				for(i = 0; i < kept.nelem; i++)
					setindex(no, mkint(i), kept.elems[i]);
				return no;
			}
			no := arrspeciescreate(orig, 0);
			k = 0;
			for(i = 0; i < n; i++){
				if(!tapresent(recv, sys->sprint("%d", i)))
					continue;
				three := array[3] of JsRead->V;
				three[0] = getindex(recv, mkint(i));
				three[1] = mkint(i);
				three[2] = orig;
				if(truthy(callv(g, rr, argat(argv, 0), argat(argv, 1), three))){
					cset(no, k, three[0]);
					k++;
				}
			}
			setprop(no, "length", mkint(k));
			return no;
		}
	}
	if(id >= N_STR_CHARAT && id <= N_STR_PADEND){
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			typethrow("String.prototype method called on null or undefined");
		s := strval(toprim(g, rr, recv, "string"));
		case id {
		N_STR_CHARAT =>
			i := tointarg(argat(argv, 0), 0);
			if(i < 0 || i >= len s)
				return mkstr("");
			return mkstr(s[i:i+1]);
		N_STR_INDEXOF =>
			return mkint(indexof(s, symstr(argat(argv, 0))));
		N_STR_SLICE or N_STR_SUBSTRING =>
			lo := tointarg(argat(argv, 0), 0);
			hi := len s;
			if(argv != nil && len argv >= 2)
				hi = tointarg(argv[1], len s);
			if(id == N_STR_SLICE){
				if(lo < 0)
					lo += len s;
				if(hi < 0)
					hi += len s;
				if(lo < 0)
					lo = 0;
				if(hi > len s)
					hi = len s;
			}else{
				if(lo < 0)
					lo = 0;
				if(hi < 0)
					hi = 0;
				if(hi > len s)
					hi = len s;
			}
			if(lo > len s)
				lo = len s;
			if(hi < lo)
				hi = lo;
			return mkstr(s[lo:hi]);
		N_STR_UPPER => return mkstr(strmap(s, 1));
		N_STR_LOWER => return mkstr(strmap(s, 0));
		N_STR_INCLUDES => return mkbool(indexof(s, symstr(argat(argv, 0))) >= 0);
		N_STR_STARTS =>
			p := symstr(argat(argv, 0));
			return mkbool(len p <= len s && s[0:len p] == p);
		N_STR_ENDS =>
			p := symstr(argat(argv, 0));
			return mkbool(len p <= len s && s[len s-len p:] == p);
		N_STR_REPEAT =>
			rx := numval(toprim(curg, currr, argat(argv, 0), "number"));
			if(isnanx(rx))
				return mkstr("");
			n := int rx;
			if(n < 0)
				errthrow(E_RANGE, "Invalid count value");
			if(n == 0 || s == "")
				return mkstr("");
			if(n > 1000000 / len s)
				errthrow(E_RANGE, "Invalid string length");
			out := "";
			for(i := 0; i < n; i++)
				out += s;
			return mkstr(out);
		N_STR_CONCAT =>
			out := s;
			if(argv != nil)
				for(i := 0; i < len argv; i++)
					out += symstr(argv[i]);
			return mkstr(out);
		N_STR_SPLIT =>
			sepv := argat(argv, 0);
			lim := 2147483647;
			if(argv != nil && len argv >= 2 &&
			   argv[1].tag != JsRead->VUNDEF)
				lim = tointarg(argv[1], 2147483647);
			if(lim < 0)
				lim = 2147483647;
			if(rxisrx(sepv)){
				if(!rxfastok(sepv))
					return mkobj(rxsplitg(g, rr, sepv, s, lim));
				res9 := rxsplit(s, sepv);
				if(res9.nelem > lim)
					res9.nelem = lim;
				return mkobj(res9);
			}
			sep := strval(sepv);
			o := ref JsRead->Obj;
			o.nkind = OK_LIST;
			if(sep == ""){
				o.elems = array[len s] of JsRead->V;
				for(i := 0; i < len s; i++)
					o.elems[i] = mkstr(s[i:i+1]);
				o.nelem = len s;
				if(o.nelem > lim)
					o.nelem = lim;
				return mkobj(o);
			}
			parts: list of JsRead->V;
			n := 0;
			start := 0;
			for(i := 0; i + len sep <= len s; ){
				if(s[i:i+len sep] == sep){
					parts = mkstr(s[start:i]) :: parts;
					n++;
					i += len sep;
					start = i;
				}else
					i++;
			}
			parts = mkstr(s[start:]) :: parts;
			n++;
			o.elems = array[n] of JsRead->V;
			for(i = n - 1; i >= 0; i--){
				o.elems[i] = hd parts;
				parts = tl parts;
			}
			o.nelem = n;
			if(o.nelem > lim)
				o.nelem = lim;
			return mkobj(o);
		N_STR_TOSTRING => return mkstr(s);
		N_STR_REPLACE =>
			av := argat(argv, 0);
			if(rxisrx(av))
				return mkstr(rxreplaceg(g, rr, av, s,
					argat(argv, 1)));
			a := strval(av);
			b := symstr(argat(argv, 1));
			at := indexof(s, a);
			if(at < 0)
				return mkstr(s);
			return mkstr(s[0:at] + b + s[at+len a:]);
		N_STR_LASTINDEXOF =>
			a := symstr(argat(argv, 0));
			found := -1;
			for(i := 0; i + len a <= len s; i++)
				if(s[i:i+len a] == a)
					found = i;
			return mkint(found);
		N_STR_CHARCODE =>
			i := tointarg(argat(argv, 0), 0);
			if(i < 0 || i >= len s)
				return mkint(0);
			return mkint(int s[i]);
		N_STR_PADSTART or N_STR_PADEND =>
			n := tointarg(argat(argv, 0), 0);
			pad := " ";
			if(argv != nil && len argv >= 2)
				pad = symstr(argv[1]);
			if(len s >= n || pad == "")
				return mkstr(s);
			fill := "";
			while(len fill < n - len s)
				fill += pad;
			fill = fill[0:n-len s];
			if(id == N_STR_PADSTART)
				return mkstr(fill + s);
			return mkstr(s + fill);
		}
	}
	if(id == N_STRING || id == N_NUMBER || id == N_BOOLEAN){
		pv: JsRead->V;
		if(id == N_STRING){
			sv := argat(argv, 0);
			if(sv.tag == JsRead->VOBJ &&
			   sv.o.nkind == OK_SYMBOL){
				if(constructing)
					typethrow("cannot convert a Symbol to a string");
				(sd1, sh1) := symdesc(sv.o);
				if(!sh1)
					pv = mkstr("Symbol()");
				else
					pv = mkstr("Symbol(" + sd1 + ")");
			}else{
				if(sv.tag == JsRead->VOBJ ||
				   sv.tag == JsRead->VFUNC)
					sv = toprim(g, rr, sv, "string");
				pv = mkstr(strval(sv));
			}
		}else if(id == N_NUMBER){
			nv0 := argat(argv, 0);
			if(nv0.tag == JsRead->VOBJ ||
			   nv0.tag == JsRead->VFUNC)
				nv0 = toprim(g, rr, nv0, "number");
			if(nv0.tag == JsRead->VUNDEF)
				pv = mkreal(infval() - infval());
			else if(nv0.tag == JsRead->VBIG)
				pv = mknum(real nv0.bigv);
			else
				pv = mknum(numval(nv0));
		}
		else{
			fl := 0;
			if(argv != nil && len argv >= 1)
				fl = truthy(argv[0]);
			pv = mkbool(fl);
		}
		if(constructing){
			o := ref JsRead->Obj;
			o.nkind = OK_BOX;
			o.pval = pv;
			if(id == N_STRING)
				o.proto = strproto;
			else if(id == N_NUMBER)
				o.proto = numproto;
			else
				o.proto = boolproto;
			sp1 := subproto();
			if(sp1 != nil)
				o.proto = sp1;
			return mkobj(o);
		}
		return pv;
	}
	if(id == N_GETBYID){
		p := domfind(strval(argv[0]));
		if(p == "")
			return mkundef();
		return mkelem(p);
	}
	if(id == N_QUERY){
		p := domsel(domroot + "/body", strval(argv[0]));
		if(p == "")
			return mkundef();
		return mkelem(p);
	}
	if(id == N_CREATE){
		o := ref JsRead->Obj;
		o.nkind = OK_ELEM;
		o.tag = strval(argv[0]);
		return mkobj(o);
	}
	if(id == N_APPEND){
		if(argv == nil || len argv < 1 || argv[0].tag != JsRead->VOBJ)
			return mkundef();
		co := argv[0].o;
		if(co.path == "" && co.tag != "" && recv.tag == JsRead->VOBJ){
			pp := recv.o.path;
			domwrite(pp + "/.new", co.tag);
			kids := domchildren(pp);
			nm := "";
			for(i := len kids - 1; i >= 0; i--)
				if(domread(pp + "/" + kids[i] + "/.tag") == co.tag){
					nm = kids[i];
					break;
				}
			if(nm == "")
				return mkundef();
			co.path = pp + "/" + nm;
			for(i = 0; i < co.nprop; i++){
				pn := co.props[i].name;
				if(pn == "textContent")
					domwrite(co.path + "/text()", strval(co.props[i].val));
				else if(pn == "className")
					domsetattr(co.path, "class", strval(co.props[i].val));
				else if(pn == "id")
					domsetattr(co.path, "id", strval(co.props[i].val));
			}
		}
		return argv[0];
	}
	if(id == N_REMOVE){
		if(argv != nil && len argv >= 1 && argv[0].tag == JsRead->VOBJ && argv[0].o.path != "")
			sys->remove(argv[0].o.path);
		return mkundef();
	}
	if(id == N_LISTEN){
		if(trace)
			sys->print("jsvm: addEventListener path=%s argv=%d recv=%d\n",
				recv.o.path, len argv, recv.tag);
		if(argv != nil && len argv >= 2 && recv.tag == JsRead->VOBJ)
			spawn evproc(recv.o.path + "/.event", argv[1]);
		return mkundef();
	}
	if(id == N_TOGGLE || id == N_ADDCLASS || id == N_REMCLASS || id == N_CONTAINS){
		if(recv.tag != JsRead->VOBJ)
			return mkundef();
		p := recv.o.path;
		c := strval(argv[0]);
		cls := domattr(p, "class");
		has := classhas(cls, c);
		if(id == N_CONTAINS)
			return mkbool(has);
		nc := cls;
		if(id == N_ADDCLASS || (id == N_TOGGLE && !has)){
			if(nc == "")
				nc = c;
			else
				nc = nc + " " + c;
		}else{
			out := "";
			start := 0;
			for(i := 0; i <= len nc; i++){
				if(i == len nc || nc[i] == ' '){
					if(i > start && nc[start:i] != c){
						if(out != "")
							out += " ";
						out += nc[start:i];
					}
					start = i + 1;
				}
			}
			nc = out;
		}
		domsetattr(p, "class", nc);
		return mkundef();
	}
	return mkundef();
}

# timers need their delay next to the task
timerproc2(ms: int, t: ref Task)
{
	sys->sleep(ms);
	timerch <-= t;
}

modbase(spec: string): string
{
	for(i := 0; i < len spec; i++)
		if(spec[i] == ':')
			return "";
	j := 0;
	for(i = 0; i < len spec; i++)
		if(spec[i] == '/')
			j = i + 1;
	return spec[j:];
}

# package a closure cell as a namespace live binding
mkbind(cell: ref JsRead->Obj): JsRead->V
{
	bo := ref JsRead->Obj;
	bo.nkind = OK_PLAIN;
	bo.isbind = 1;
	bo.cell = cell;
	return mkobj(bo);
}

addamb(idx: int, name: string)
{
	amblist = sys->sprint("%d:%s", idx, name) :: amblist;
}

isamb(idx: int, name: string): int
{
	k := sys->sprint("%d:%s", idx, name);
	for(l := amblist; l != nil; l = tl l)
		if(hd l == k)
			return 1;
	return 0;
}

modindex(nm: string): int
{
	for(i := 0; i < modn; i++)
		if(modspec[i] == nm)
			return i;
	return -1;
}

exportidx(m: ref JsRead->Mod, name: string): int
{
	for(i := 0; i < m.nexport; i++)
		if(m.exports[i].name == name)
			return i;
	return -1;
}

# the cell behind a namespace export, or nil
nsgetcell(ns: JsRead->V, name: string): ref JsRead->Obj
{
	if(ns.tag != JsRead->VOBJ)
		return nil;
	for(i := 0; i < ns.o.nprop; i++){
		p := ns.o.props[i];
		if(p.name != name)
			continue;
		if(p.val.tag == JsRead->VOBJ && p.val.o != nil &&
		   p.val.o.isbind != 0)
			return p.val.o.cell;
	}
	return nil;
}

# read a module from the bundle and register it without evaluating it
registermodule(nm: string): int
{
	if(nm == "" || moddir == "" || modn >= len modspec)
		return -1;
	(data, err) := readfile(moddir + "/" + nm + ".bc");
	if(err != ""){
		(em, e2) := readfile(moddir + "/" + nm + ".bc.err");
		if(e2 == "" && len em > 0){
			me := mkerr(E_SYNTAX,
				"module '" + nm + "' failed to compile");
			throwval = me;
			raise "js: throw";
		}
		return -1;
	}
	(r2, rerr) := jsread->read(data);
	if(rerr != "" || r2.root.tag != JsRead->VMOD ||
	   r2.root.m == nil || r2.root.m.func == nil)
		return -1;
	m := r2.root.m;
	nsi := modn;
	ns := ref JsRead->Obj;
	ns.nkind = OK_PLAIN;
	ns.isns = 1;
	ns.nullproto = 1;
	modspec[nsi] = nm;
	modns[nsi] = mkobj(ns);
	modmods[nsi] = m;
	modloading[nsi] = 0;
	modn++;
	return nsi;
}

# load and evaluate a module from the per-directory bytecode bundle
loadmodule(spec: string): JsRead->V
{
	nm := modbase(spec);
	if(nm == "" || moddir == "")
		return mkundef();
	i1 := modindex(nm);
	if(i1 >= 0){
		if(moderr[i1].tag != JsRead->VUNDEF){
			throwval = moderr[i1];
			raise "js: throw";
		}
		if(moddone[i1] == 0 && modloading[i1] == 0){
			moddefer[i1] = 0;
			evalmodule(i1);
		}
		return modns[i1];
	}
	nsi := registermodule(nm);
	if(nsi < 0)
		return mkundef();
	evalmodule(nsi);
	return modns[nsi];
}

# link imports and evaluate a registered module
evalmodule(nsi: int)
{
	if(moddone[nsi] != 0)
		return;
	modloading[nsi] = 1;
	m := modmods[nsi];
	f := m.func;
	ns := modns[nsi].o;
	# evaluate side-effect dependencies (bare imports have no import entry)
	for(ri := 0; ri < len m.reqs; ri++)
		loadmodule(m.reqs[ri].name);
	env := array[f.nclose] of ref JsRead->Obj;
	for(i2 := 0; i2 < f.nclose; i2++){
		e := ref JsRead->Obj;
		e.pval = mkundef();
		env[i2] = e;
	}
	for(i3 := 0; i3 < m.nimport; i3++){
		imp := m.imports[i3];
		depname := "";
		if(imp.req >= 0 && imp.req < len m.reqs)
			depname = m.reqs[imp.req].name;
		dep := loadmodule(depname);
		if(imp.vidx < 0 || imp.vidx >= len env)
			continue;
		if(dep.tag == JsRead->VUNDEF){
			env[imp.vidx].pval = mkundef();
			continue;
		}
		if(imp.isstar != 0 || imp.name == "*"){
			env[imp.vidx].pval = dep;
			continue;
		}
		di1 := modindex(modbase(depname));
		if(di1 >= 0 && isamb(di1, imp.name)){
			ie := mkerr(E_SYNTAX,
				"ambiguous import " + imp.name);
			moderr[nsi] = ie;
			throwval = ie;
			raise "js: throw";
		}
		di2 := modindex(modbase(depname));
		if(di2 >= 0 && moddone[di2] != 0 &&
		   !hasplain(dep.o, imp.name)){
			ne := mkerr(E_SYNTAX,
				"export '" + imp.name + "' not found");
			moderr[nsi] = ne;
			throwval = ne;
			raise "js: throw";
		}
		dc := nsgetcell(dep, imp.name);
		if(dc != nil)
			env[imp.vidx] = dc;
		else
			env[imp.vidx].pval = getprop(dep, imp.name);
	}
	mv: JsRead->V;
	mv.tag = JsRead->VFUNC;
	mv.f = f;
	mv.env = env;
	# link phase: initialize hoisted module bindings with this === true
	callv(curg, currr, mv, mkbool(1), nil);
	# evaluation phase: run the module body with this === undefined
	bodyp := callv(curg, currr, mv, mkundef(), nil);
	if(bodyp.tag == JsRead->VOBJ && bodyp.o.nkind == OK_PROMISE &&
	   bodyp.o.pstate == 2){
		e := bodyp.o.pval;
		bodyp.o.pstate = 1;
		bodyp.o.pval = mkundef();
		moderr[nsi] = e;
		throwval = e;
		raise "js: throw";
	}
	fillmodule(nsi, env);
	modloading[nsi] = 0;
	moddone[nsi] = 1;
}

# populate a module namespace from its export table
fillmodule(nsi: int, env: array of ref JsRead->Obj)
{
	m := modmods[nsi];
	ns := modns[nsi].o;
	# local exports first: cells exist and are readable by re-exports
	for(i4 := 0; i4 < m.nexport; i4++){
		ex := m.exports[i4];
		if(ex.kind != 0)
			continue;
		if(ex.vidx >= 0 && ex.vidx < len env){
			setplain(ns, ex.name, mkbind(env[ex.vidx]));
			pfset(ns, ex.name, P_NONCONF, 1);
		}
	}
	# indirect re-exports share the dependency's cell
	for(i4 = 0; i4 < m.nexport; i4++){
		ex := m.exports[i4];
		if(ex.kind == 0)
			continue;
		depname := "";
		if(ex.req >= 0 && ex.req < len m.reqs)
			depname = m.reqs[ex.req].name;
		dep := loadmodule(depname);
		di3 := modindex(modbase(depname));
		if(dep.tag != JsRead->VUNDEF && ex.local != "*" &&
		   di3 >= 0 && moddone[di3] != 0 &&
		   !hasplain(dep.o, ex.local)){
			ne2 := mkerr(E_SYNTAX,
				"export '" + ex.local + "' not found");
			moderr[nsi] = ne2;
			throwval = ne2;
			raise "js: throw";
		}
		if(dep.tag != JsRead->VUNDEF && ex.local != "*"){
			di0 := modindex(modbase(depname));
			if(di0 >= 0 && isamb(di0, ex.local)){
				ae := mkerr(E_SYNTAX,
					"ambiguous export " + ex.local);
				moderr[nsi] = ae;
				throwval = ae;
				raise "js: throw";
			}
			di := modindex(modbase(depname));
			if(di >= 0 && modloading[di] != 0){
				ei := exportidx(modmods[di], ex.local);
				if(ei >= 0 &&
				   modmods[di].exports[ei].kind != 0){
					ce := mkerr(E_SYNTAX,
						"circular import of " +
						ex.local);
					moderr[nsi] = ce;
					throwval = ce;
					raise "js: throw";
				}
			}
		}
		dc: ref JsRead->Obj;
		if(dep.tag == JsRead->VUNDEF)
			dc = ref JsRead->Obj;
		else if(ex.local == "*")
			dc = ref JsRead->Obj;
		else
			dc = nsgetcell(dep, ex.local);
		if(dc == nil)
			dc = ref JsRead->Obj;
		if(dc.pval.tag == JsRead->VUNDEF){
			if(ex.local == "*" && dep.tag != JsRead->VUNDEF)
				dc.pval = dep;
			else if(dep.tag != JsRead->VUNDEF)
				dc.pval = getprop(dep, ex.local);
			else
				dc.pval = mkundef();
		}
		setplain(ns, ex.name, mkbind(dc));
		pfset(ns, ex.name, P_NONCONF, 1);
	}
	# export * from ...
	snames: list of string = nil;
	scells: list of ref JsRead->Obj = nil;
	for(si := 0; si < m.nstar; si++){
		req := m.stars[si];
		if(req < 0 || req >= len m.reqs)
			continue;
		dep := loadmodule(m.reqs[req].name);
		if(dep.tag == JsRead->VUNDEF || dep.tag != JsRead->VOBJ)
			continue;
		for(pi := 0; pi < dep.o.nprop; pi++){
			pn := dep.o.props[pi].name;
			if(pn == "default" || pn == "@@toStringTag")
				continue;
			dc := nsgetcell(dep, pn);
			if(dc == nil)
				continue;
			if(hasplain(ns, pn)){
				prev: ref JsRead->Obj;
				prev = nil;
				wasstar := 0;
				sl := snames;
				cl := scells;
				for(; sl != nil; sl = tl sl){
					if(hd sl == pn){
						wasstar = 1;
						prev = hd cl;
						break;
					}
					cl = tl cl;
				}
				if(wasstar && prev != dc){
					pv0 := prev.pval;
					dv0 := dc.pval;
					if(pv0.tag == JsRead->VOBJ &&
					   dv0.tag == JsRead->VOBJ &&
					   pv0.o == dv0.o)
						continue;
					addamb(nsi, pn);
					continue;
				}
				continue;
			}
			snames = pn :: snames;
			scells = dc :: scells;
			setplain(ns, pn, mkbind(dc));
			pfset(ns, pn, P_NONCONF, 1);
		}
	}
	# ambiguous star exports are omitted from the namespace
	for(l := amblist; l != nil; l = tl l){
		k := hd l;
		cpos := 0;
		for(ci := 0; ci < len k; ci++)
			if(k[ci] == ':'){ cpos = ci; break; }
		if(cpos == 0)
			continue;
		if(int k[0:cpos] == nsi){
			an := k[cpos+1:];
			delprop(mkobj(ns), mkstr(an));
		}
	}
	setplain(ns, "@@toStringTag", mkstr("Module"));
	pfset(ns, "@@toStringTag",
		P_NONENUM | P_NONWRITE | P_NONCONF, 1);
	ns.frozen = 1;
}

# register the root module so a dynamic self-import reuses its namespace
registerroot(m: ref JsRead->Mod): int
{
	nm := modbase(m.name);
	if(nm == "" || modn >= len modspec)
		return -1;
	i := modindex(nm);
	if(i >= 0)
		return i;
	nsi := modn;
	ns := ref JsRead->Obj;
	ns.nkind = OK_PLAIN;
	ns.isns = 1;
	ns.nullproto = 1;
	modspec[nsi] = nm;
	modns[nsi] = mkobj(ns);
	modmods[nsi] = m;
	modloading[nsi] = 1;
	modn++;
	return nsi;
}

readtext(path: string): (string, string)
{
	(buf, err) := readfile(path);
	if(err != "")
		return ("", err);
	return (string buf[0:len buf], "");
}

# evaluate the asynchronous transitive dependencies of a deferred module
deferwalk(i: int, seen: array of int)
{
	if(i < 0 || i >= modn || seen[i] != 0)
		return;
	seen[i] = 1;
	if(modmods[i].tla != 0){
		evalmodule(i);
		return;
	}
	m := modmods[i];
	for(k := 0; k < len m.reqs; k++){
		nm := modbase(m.reqs[k].name);
		di := modindex(nm);
		if(di < 0)
			di = registermodule(nm);
		if(di >= 0)
			deferwalk(di, seen);
	}
}

deferprep(i: int)
{
	seen := array[len modspec] of int;
	m := modmods[i];
	for(k := 0; k < len m.reqs; k++){
		nm := modbase(m.reqs[k].name);
		di := modindex(nm);
		if(di < 0)
			di = registermodule(nm);
		if(di >= 0){
			if(modmods[di].tla != 0)
				evalmodule(di);
			else
				deferwalk(di, seen);
		}
	}
}

# dynamic import: validate options, honor text/json modules, load a real module
importinto(g: ref G, rr: ref JsRead->R, spv: JsRead->V,
           ov: JsRead->V, pr: JsRead->V, phase: int)
{
	spec := strval(toprim(g, rr, spv, "string"));
	typ := "";
	if(ov.tag != JsRead->VUNDEF){
		if(!((ov.tag == JsRead->VOBJ &&
		      ov.o.nkind != OK_SYMBOL) ||
		     ov.tag == JsRead->VFUNC)){
			rejectp(pr, mkerr(E_TYPE,
				"import options must be an object"));
			return;
		}
		w := getprop(ov, "with");
		if(w.tag != JsRead->VUNDEF){
			if(!((w.tag == JsRead->VOBJ &&
			      w.o.nkind != OK_SYMBOL) ||
			     w.tag == JsRead->VFUNC)){
				rejectp(pr, mkerr(E_TYPE,
					"import attributes must be an object"));
				return;
			}
			ks: ref JsRead->Obj;
			if(w.o.nkind == OK_PROXY)
				ks = objkeysall(w.o);
			else
				ks = objkeys(w.o);
			for(i := 0; i < ks.nelem; i++){
				if(ks.elems[i].tag != JsRead->VSTR)
					continue;
				kn := ks.elems[i].s;
				if(len kn >= 2 && kn[0:2] == "@@")
					continue;
				if(w.o.nkind == OK_PROXY){
					dsc := proxy_desc(w, kn);
					if(dsc.tag != JsRead->VOBJ)
						continue;
					if(!truthy(getprop(dsc, "enumerable")))
						continue;
				}
				vv := getprop(w, kn);
				if(vv.tag != JsRead->VSTR){
					rejectp(pr, mkerr(E_TYPE,
						"import attribute value must be a string"));
					return;
				}
				if(kn == "type")
					typ = vv.s;
			}
		}
	}
	if(typ == "text" || typ == "json"){
		(txt, err) := readtext(moddir + "/" + modbase(spec));
		if(err != ""){
			rejectp(pr, mkerr(E_TYPE,
				"Cannot find module '" + spec + "'"));
			return;
		}
		dv := mkstr(txt);
		if(typ == "json"){
			jv := getg(g, "JSON");
			pf := getprop(jv, "parse");
			dv = callv(g, rr, pf, jv,
				array[1] of {* => mkstr(txt)});
		}
		ns := ref JsRead->Obj;
		ns.nkind = OK_PLAIN;
		ns.isns = 1;
		ns.nullproto = 1;
		setplain(ns, "default", dv);
		pfset(ns, "default", P_NONCONF, 1);
		setplain(ns, "@@toStringTag", mkstr("Module"));
		pfset(ns, "@@toStringTag",
			P_NONENUM | P_NONWRITE | P_NONCONF, 1);
		ns.frozen = 1;
		resolvep(pr, mkobj(ns));
		return;
	}
	if(phase == 2){
		# source phase imports are not available for source text modules
		i := modindex(modbase(spec));
		if(i < 0)
			i = registermodule(modbase(spec));
		if(i < 0){
			rejectp(pr, mkerr(E_TYPE,
				"Cannot find module '" + spec + "'"));
			return;
		}
		rejectp(pr, mkerr(E_SYNTAX,
			"source phase import is not available"));
		return;
	}
	if(phase == 1){
		i := modindex(modbase(spec));
		if(i < 0)
			i = registermodule(modbase(spec));
		if(i < 0){
			rejectp(pr, mkerr(E_TYPE,
				"Cannot find module '" + spec + "'"));
			return;
		}
		if(moderr[i].tag != JsRead->VUNDEF){
			rejectp(pr, moderr[i]);
			return;
		}
		if(modmods[i].tla != 0){
			evalmodule(i);
		}else{
			moddefer[i] = 1;
			deferprep(i);
		}
		fulfillp(pr, modns[i]);
		return;
	}
	dep := loadmodule(spec);
	if(dep.tag == JsRead->VUNDEF){
		rejectp(pr, mkerr(E_TYPE,
			"Cannot find module '" + spec + "'"));
		return;
	}
	resolvep(pr, dep);
}

# closure cells and import bindings for the root module
rootenv(m: ref JsRead->Mod): array of ref JsRead->Obj
{
	f := m.func;
	for(ri := 0; ri < len m.reqs; ri++)
		loadmodule(m.reqs[ri].name);
	env := array[f.nclose] of ref JsRead->Obj;
	for(i2 := 0; i2 < f.nclose; i2++){
		e := ref JsRead->Obj;
		e.pval = mkundef();
		env[i2] = e;
	}
	for(i3 := 0; i3 < m.nimport; i3++){
		imp := m.imports[i3];
		if(imp.vidx < 0 || imp.vidx >= len env)
			continue;
		depname := "";
		if(imp.req >= 0 && imp.req < len m.reqs)
			depname = m.reqs[imp.req].name;
		dep := loadmodule(depname);
		if(dep.tag == JsRead->VUNDEF){
			env[imp.vidx].pval = mkundef();
			continue;
		}
		if(imp.isstar != 0 || imp.name == "*"){
			env[imp.vidx].pval = dep;
			continue;
		}
		di1 := modindex(modbase(depname));
		if(di1 >= 0 && isamb(di1, imp.name)){
			ie := mkerr(E_SYNTAX,
				"ambiguous import " + imp.name);
			throwval = ie;
			raise "js: throw";
		}
		di2 := modindex(modbase(depname));
		if(di2 >= 0 && moddone[di2] != 0 &&
		   !hasplain(dep.o, imp.name)){
			ne := mkerr(E_SYNTAX,
				"export '" + imp.name + "' not found");
			moderr[modn - 1] = ne;
			throwval = ne;
			raise "js: throw";
		}
		dc := nsgetcell(dep, imp.name);
		if(dc != nil)
			env[imp.vidx] = dc;
		else
			env[imp.vidx].pval = getprop(dep, imp.name);
	}
	return env;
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

# ---------- execution ----------

K_INVALID, K_PUSH_I32, K_PUSH_M1, K_PUSH_0, K_PUSH_1, K_PUSH_2, K_PUSH_3,
K_PUSH_4, K_PUSH_5, K_PUSH_6, K_PUSH_7, K_ADD, K_SUB, K_MUL, K_DIV,
K_FCLOSURE8, K_FCLOSURE, K_DEFINE_VAR, K_CHECK_DEFINE_VAR, K_DEFINE_FUNC,
K_GET_VAR, K_PUT_VAR, K_EVAL,
K_GET_LOC0, K_GET_LOC1, K_GET_LOC2, K_GET_LOC3,
K_PUT_LOC0, K_PUT_LOC1, K_PUT_LOC2, K_PUT_LOC3,
K_SET_LOC0, K_SET_LOC1, K_SET_LOC2, K_SET_LOC3,
K_GET_LOC, K_PUT_LOC, K_SET_LOC,
K_GET_ARG0, K_GET_ARG1, K_GET_ARG2, K_GET_ARG3,
K_PUT_ARG0, K_PUT_ARG1, K_PUT_ARG2, K_PUT_ARG3,
K_SET_ARG0, K_SET_ARG1, K_SET_ARG2, K_SET_ARG3,
K_GET_ARG, K_PUT_ARG, K_SET_ARG,
K_PUSH_I8, K_PUSH_I16, K_PUSH_ATOM, K_PUSH_EMPTY, K_PUSH_CONST, K_PUSH_CONST8,
K_OBJECT, K_DEFINE_FIELD, K_ARRAY_FROM,
K_UNDEFINED, K_NULL, K_PUSH_FALSE, K_PUSH_TRUE, K_PUSH_THIS, K_SPECIAL_OBJECT,
K_PUSH_BIGINT,
K_GET_LOC8, K_PUT_LOC8, K_SET_LOC8,
K_IS_UNDEF, K_IS_NULL, K_LNOT, K_INC, K_DEC, K_POST_INC, K_POST_DEC,
K_MOD, K_DELETE, K_GET_VAR_UNDEF, K_SET_LOC_UNINIT, K_SET_NAME, K_GET_FIELD2, K_GET_FIELD, K_PUT_FIELD, K_GET_ARRAY, K_GET_LENGTH,
K_CALL_CTOR, K_CALL_METHOD, K_TAIL_CALL_METHOD, K_TYPEOF, K_THROW, K_IF_TRUE8, K_IF_FALSE8, K_GOTO8,
K_LT, K_LTE, K_GT, K_GTE, K_EQ, K_NEQ, K_SEQ, K_SNE, K_DEC_LOC,
K_CATCH, K_NIP_CATCH, K_GOSUB, K_RET, K_THROW_ERROR,
K_DUP1, K_DUP2, K_DUP3, K_INSERT2, K_INSERT3, K_INSERT4,
K_PERM3, K_PERM4, K_PERM5, K_SWAP, K_INSTANCEOF, K_NEG, K_PLUS,
K_TAIL_CALL, K_PUT_VAR_INIT, K_IF_FALSE, K_IF_TRUE, K_GOTO, K_GET_LOC_CHECK,
K_TO_OBJECT, K_TYPEOF_IS_FUNC, K_TYPEOF_IS_UNDEF,
K_FOR_OF_START, K_FOR_OF_NEXT, K_ITER_NEXT, K_ITER_VALUE_DONE, K_ITER_CLOSE,
K_MAKE_VAR_REF, K_MAKE_LOC_REF, K_MAKE_ARG_REF, K_GET_REF_VALUE,
K_PUT_REF_VALUE, K_ROT3L, K_ROT3R, K_ROT4L,
K_GET_ARRAY_EL2, K_GET_ARRAY_EL3, K_PUT_ARRAY_EL, K_TO_PROPKEY, K_IN,
K_IS_UNDEF_OR_NULL,
K_DEFINE_CLASS, K_CHECK_CTOR, K_INIT_CTOR, K_GET_SUPER, K_POW, K_PUT_LOC_CHECK_INIT, K_GET_LOC_CHECKTHIS, K_CHECK_VAR, K_INC_LOC, K_SET_NAME_COMPUTED, K_FOR_IN_START, K_FOR_IN_NEXT, K_DELETE_VAR, K_REGEXP,
K_GET_VAR_REF, K_PUT_VAR_REF, K_SET_VAR_REF, K_VAR_REF0, K_VAR_REF1,
K_VAR_REF2, K_VAR_REF3, K_PUT_VAR_REF0, K_PUT_VAR_REF1, K_PUT_VAR_REF2,
K_PUT_VAR_REF3, K_SET_VAR_REF0, K_SET_VAR_REF1, K_SET_VAR_REF2,
K_SET_VAR_REF3, K_GET_VAR_REF_CHECK, K_PUT_VAR_REF_CHECK,
K_YIELD, K_INITIAL_YIELD, K_RETURN_ASYNC, K_GOTO16, K_PUT_LOC_CHECK, K_CLOSE_LOC, K_AND, K_OR, K_XOR, K_NOT,
K_SHL, K_SAR, K_SHR, K_DEFINE_ARRAY_EL, K_APPEND, K_DEFINE_METHOD, K_COPY_DATA,
K_CALL0, K_CALL1, K_CALL2, K_CALL3, K_CALL, K_RETURN, K_RETURN_UNDEF, K_DUP, K_DROP,
K_PUT_VAR_STRICT, K_NIP, K_SWAP2, K_SET_PROTO, K_ADD_LOC, K_REST, K_APPLY,
K_SET_HOME_OBJECT, K_GET_SUPER_VALUE, K_PUT_SUPER_VALUE, K_DEFINE_METHOD_COMPUTED,
K_ITER_CHECK_OBJECT, K_CHECK_CTOR_RETURN, K_AWAIT,
K_FOR_AWAIT_OF_START, K_FOR_AWAIT_OF_NEXT,
K_PRIVATE_SYMBOL, K_DEFINE_PRIVATE_FIELD, K_GET_PRIVATE_FIELD,
K_PUT_PRIVATE_FIELD, K_ADD_BRAND, K_CHECK_BRAND, K_PRIVATE_IN,
K_WITH_GET_VAR, K_WITH_PUT_VAR, K_WITH_DELETE_VAR, K_WITH_MAKE_REF,
K_WITH_GET_REF, K_YIELD_STAR, K_ASYNC_YIELD_STAR, K_ITER_CALL,
K_APPLY_EVAL, K_IMPORT, K_IMPORT_DEFER, K_IMPORT_SOURCE, K_DEFINE_CLASS_COMPUTED,
K_PUT_VAR_REF_CHECK_INIT, K_MAKE_VAR_REF_REF: con iota;

kind: array of int;

OpName: adt {
	name:	string;
	k:	int;
};

ktab: array of OpName;

initkind()
{
	ktab = array[] of {
		OpName("push_i32", K_PUSH_I32),
		OpName("push_minus1", K_PUSH_M1),
		OpName("push_0", K_PUSH_0),
		OpName("push_1", K_PUSH_1),
		OpName("push_2", K_PUSH_2),
		OpName("push_3", K_PUSH_3),
		OpName("push_4", K_PUSH_4),
		OpName("push_5", K_PUSH_5),
		OpName("push_6", K_PUSH_6),
		OpName("push_7", K_PUSH_7),
		OpName("add", K_ADD),
		OpName("sub", K_SUB),
		OpName("mul", K_MUL),
		OpName("div", K_DIV),
		OpName("fclosure8", K_FCLOSURE8),
		OpName("fclosure", K_FCLOSURE),
		OpName("define_var", K_DEFINE_VAR),
		OpName("check_define_var", K_CHECK_DEFINE_VAR),
		OpName("define_func", K_DEFINE_FUNC),
		OpName("get_var", K_GET_VAR),
		OpName("eval", K_EVAL),
		OpName("put_var", K_PUT_VAR),
		OpName("get_loc0", K_GET_LOC0),
		OpName("get_loc1", K_GET_LOC1),
		OpName("get_loc2", K_GET_LOC2),
		OpName("get_loc3", K_GET_LOC3),
		OpName("put_loc0", K_PUT_LOC0),
		OpName("put_loc1", K_PUT_LOC1),
		OpName("put_loc2", K_PUT_LOC2),
		OpName("put_loc3", K_PUT_LOC3),
		OpName("set_loc0", K_SET_LOC0),
		OpName("set_loc1", K_SET_LOC1),
		OpName("set_loc2", K_SET_LOC2),
		OpName("set_loc3", K_SET_LOC3),
		OpName("get_loc", K_GET_LOC),
		OpName("put_loc", K_PUT_LOC),
		OpName("set_loc", K_SET_LOC),
		OpName("get_arg0", K_GET_ARG0),
		OpName("get_arg1", K_GET_ARG1),
		OpName("get_arg2", K_GET_ARG2),
		OpName("get_arg3", K_GET_ARG3),
		OpName("put_arg0", K_PUT_ARG0),
		OpName("put_arg1", K_PUT_ARG1),
		OpName("put_arg2", K_PUT_ARG2),
		OpName("put_arg3", K_PUT_ARG3),
		OpName("set_arg0", K_SET_ARG0),
		OpName("set_arg1", K_SET_ARG1),
		OpName("set_arg2", K_SET_ARG2),
		OpName("set_arg3", K_SET_ARG3),
		OpName("get_arg", K_GET_ARG),
		OpName("put_arg", K_PUT_ARG),
		OpName("set_arg", K_SET_ARG),
		OpName("push_i8", K_PUSH_I8),
		OpName("push_i16", K_PUSH_I16),
		OpName("undefined", K_UNDEFINED),
		OpName("null", K_NULL),
		OpName("push_false", K_PUSH_FALSE),
		OpName("push_true", K_PUSH_TRUE),
		OpName("push_this", K_PUSH_THIS),
		OpName("special_object", K_SPECIAL_OBJECT),
		OpName("push_bigint_i32", K_PUSH_BIGINT),
		OpName("get_array_el2", K_GET_ARRAY_EL2),
		OpName("get_array_el3", K_GET_ARRAY_EL3),
		OpName("put_array_el", K_PUT_ARRAY_EL),
		OpName("to_propkey", K_TO_PROPKEY),
		OpName("in", K_IN),
		OpName("is_undefined_or_null", K_IS_UNDEF_OR_NULL),
		OpName("pow", K_POW),
		OpName("with_get_var", K_WITH_GET_VAR),
		OpName("with_put_var", K_WITH_PUT_VAR),
		OpName("with_delete_var", K_WITH_DELETE_VAR),
		OpName("with_make_ref", K_WITH_MAKE_REF),
		OpName("with_get_ref", K_WITH_GET_REF),
		OpName("private_symbol", K_PRIVATE_SYMBOL),
		OpName("define_private_field", K_DEFINE_PRIVATE_FIELD),
		OpName("get_private_field", K_GET_PRIVATE_FIELD),
		OpName("put_private_field", K_PUT_PRIVATE_FIELD),
		OpName("add_brand", K_ADD_BRAND),
		OpName("check_brand", K_CHECK_BRAND),
		OpName("private_in", K_PRIVATE_IN),
		OpName("put_var_strict", K_PUT_VAR_STRICT),
		OpName("nip", K_NIP),
		OpName("swap2", K_SWAP2),
		OpName("set_proto", K_SET_PROTO),
		OpName("add_loc", K_ADD_LOC),
		OpName("rest", K_REST),
		OpName("apply", K_APPLY),
		OpName("apply_eval", K_APPLY_EVAL),
		OpName("import", K_IMPORT),
		OpName("import_defer", K_IMPORT_DEFER),
		OpName("import_source", K_IMPORT_SOURCE),
		OpName("define_class_computed", K_DEFINE_CLASS_COMPUTED),
		OpName("put_var_ref_check_init", K_PUT_VAR_REF_CHECK_INIT),
		OpName("make_var_ref_ref", K_MAKE_VAR_REF_REF),
		OpName("set_home_object", K_SET_HOME_OBJECT),
		OpName("get_super_value", K_GET_SUPER_VALUE),
		OpName("put_super_value", K_PUT_SUPER_VALUE),
		OpName("define_method_computed", K_DEFINE_METHOD_COMPUTED),
		OpName("iterator_check_object", K_ITER_CHECK_OBJECT),
		OpName("await", K_AWAIT),
		OpName("for_await_of_start", K_FOR_AWAIT_OF_START),
		OpName("for_await_of_next", K_FOR_AWAIT_OF_NEXT),
		OpName("check_ctor_return", K_CHECK_CTOR_RETURN),
		OpName("define_class", K_DEFINE_CLASS),
		OpName("check_ctor", K_CHECK_CTOR),
		OpName("init_ctor", K_INIT_CTOR),
		OpName("get_super", K_GET_SUPER),
		OpName("put_loc_check_init", K_PUT_LOC_CHECK_INIT),
		OpName("get_loc_checkthis", K_GET_LOC_CHECKTHIS),
		OpName("for_in_start", K_FOR_IN_START),
		OpName("for_in_next", K_FOR_IN_NEXT),
		OpName("delete_var", K_DELETE_VAR),
		OpName("regexp", K_REGEXP),
		OpName("check_var", K_CHECK_VAR),
		OpName("inc_loc", K_INC_LOC),
		OpName("set_name_computed", K_SET_NAME_COMPUTED),
		OpName("get_var_ref", K_GET_VAR_REF),
		OpName("put_var_ref", K_PUT_VAR_REF),
		OpName("set_var_ref", K_SET_VAR_REF),
		OpName("get_var_ref0", K_VAR_REF0),
		OpName("get_var_ref1", K_VAR_REF1),
		OpName("get_var_ref2", K_VAR_REF2),
		OpName("get_var_ref3", K_VAR_REF3),
		OpName("put_var_ref0", K_PUT_VAR_REF0),
		OpName("put_var_ref1", K_PUT_VAR_REF1),
		OpName("put_var_ref2", K_PUT_VAR_REF2),
		OpName("put_var_ref3", K_PUT_VAR_REF3),
		OpName("set_var_ref0", K_SET_VAR_REF0),
		OpName("set_var_ref1", K_SET_VAR_REF1),
		OpName("set_var_ref2", K_SET_VAR_REF2),
		OpName("set_var_ref3", K_SET_VAR_REF3),
		OpName("get_var_ref_check", K_GET_VAR_REF_CHECK),
		OpName("put_var_ref_check", K_PUT_VAR_REF_CHECK),
		OpName("yield", K_YIELD),
		OpName("yield_star", K_YIELD_STAR),
		OpName("async_yield_star", K_ASYNC_YIELD_STAR),
		OpName("initial_yield", K_INITIAL_YIELD),
		OpName("return_async", K_RETURN_ASYNC),
		OpName("goto16", K_GOTO16),
		OpName("put_loc_check", K_PUT_LOC_CHECK),
		OpName("close_loc", K_CLOSE_LOC),
		OpName("and", K_AND),
		OpName("or", K_OR),
		OpName("xor", K_XOR),
		OpName("not", K_NOT),
		OpName("shl", K_SHL),
		OpName("sar", K_SAR),
		OpName("shr", K_SHR),
		OpName("define_array_el", K_DEFINE_ARRAY_EL),
		OpName("copy_data_properties", K_COPY_DATA),
		OpName("append", K_APPEND),
		OpName("define_method", K_DEFINE_METHOD),
		OpName("for_of_start", K_FOR_OF_START),
		OpName("for_of_next", K_FOR_OF_NEXT),
		OpName("iterator_next", K_ITER_NEXT),
		OpName("iterator_call", K_ITER_CALL),
		OpName("iterator_get_value_done", K_ITER_VALUE_DONE),
		OpName("iterator_close", K_ITER_CLOSE),
		OpName("make_var_ref", K_MAKE_VAR_REF),
		OpName("make_loc_ref", K_MAKE_LOC_REF),
		OpName("make_arg_ref", K_MAKE_ARG_REF),
		OpName("get_ref_value", K_GET_REF_VALUE),
		OpName("put_ref_value", K_PUT_REF_VALUE),
		OpName("rot3l", K_ROT3L),
		OpName("rot3r", K_ROT3R),
		OpName("rot4l", K_ROT4L),
		OpName("tail_call", K_TAIL_CALL),
		OpName("put_var_init", K_PUT_VAR_INIT),
		OpName("if_false", K_IF_FALSE),
		OpName("if_true", K_IF_TRUE),
		OpName("goto", K_GOTO),
		OpName("get_loc_check", K_GET_LOC_CHECK),
		OpName("to_object", K_TO_OBJECT),
		OpName("typeof_is_function", K_TYPEOF_IS_FUNC),
		OpName("typeof_is_undefined", K_TYPEOF_IS_UNDEF),
		OpName("neg", K_NEG),
		OpName("plus", K_PLUS),
		OpName("instanceof", K_INSTANCEOF),
		OpName("dup1", K_DUP1),
		OpName("dup2", K_DUP2),
		OpName("dup3", K_DUP3),
		OpName("insert2", K_INSERT2),
		OpName("insert3", K_INSERT3),
		OpName("insert4", K_INSERT4),
		OpName("perm3", K_PERM3),
		OpName("perm4", K_PERM4),
		OpName("perm5", K_PERM5),
		OpName("swap", K_SWAP),
		OpName("catch", K_CATCH),
		OpName("nip_catch", K_NIP_CATCH),
		OpName("gosub", K_GOSUB),
		OpName("ret", K_RET),
		OpName("throw_error", K_THROW_ERROR),
		OpName("is_undefined", K_IS_UNDEF),
		OpName("is_null", K_IS_NULL),
		OpName("lnot", K_LNOT),
		OpName("inc", K_INC),
		OpName("dec", K_DEC),
		OpName("post_inc", K_POST_INC),
		OpName("post_dec", K_POST_DEC),
		OpName("mod", K_MOD),
		OpName("delete", K_DELETE),
		OpName("get_var_undef", K_GET_VAR_UNDEF),
		OpName("set_loc_uninitialized", K_SET_LOC_UNINIT),
		OpName("set_name", K_SET_NAME),
		OpName("get_loc8", K_GET_LOC8),
		OpName("put_loc8", K_PUT_LOC8),
		OpName("set_loc8", K_SET_LOC8),
		OpName("object", K_OBJECT),
		OpName("define_field", K_DEFINE_FIELD),
		OpName("array_from", K_ARRAY_FROM),
		OpName("push_const", K_PUSH_CONST),
		OpName("push_const8", K_PUSH_CONST8),
		OpName("push_atom_value", K_PUSH_ATOM),
		OpName("push_empty_string", K_PUSH_EMPTY),
		OpName("get_field2", K_GET_FIELD2),
		OpName("get_field", K_GET_FIELD),
		OpName("put_field", K_PUT_FIELD),
		OpName("get_array_el", K_GET_ARRAY),
		OpName("get_length", K_GET_LENGTH),
		OpName("typeof", K_TYPEOF),
		OpName("throw", K_THROW),
		OpName("call_constructor", K_CALL_CTOR),
		OpName("call_method", K_CALL_METHOD),
		OpName("tail_call_method", K_TAIL_CALL_METHOD),
		OpName("if_true8", K_IF_TRUE8),
		OpName("if_false8", K_IF_FALSE8),
		OpName("goto8", K_GOTO8),
		OpName("lt", K_LT),
		OpName("lte", K_LTE),
		OpName("gt", K_GT),
		OpName("gte", K_GTE),
		OpName("eq", K_EQ),
		OpName("neq", K_NEQ),
		OpName("strict_eq", K_SEQ),
		OpName("strict_neq", K_SNE),
		OpName("dec_loc", K_DEC_LOC),
		OpName("call0", K_CALL0),
		OpName("call1", K_CALL1),
		OpName("call2", K_CALL2),
		OpName("call3", K_CALL3),
		OpName("call", K_CALL),
		OpName("return", K_RETURN),
		OpName("return_undef", K_RETURN_UNDEF),
		OpName("dup", K_DUP),
		OpName("drop", K_DROP),
	};
	kind = array[256] of int;
	for(i := 0; i < 256; i++)
		kind[i] = K_INVALID;
	for(i = 0; i < 256; i++){
		nm := meta->opname(i);
		for(j := 0; j < len ktab; j++)
			if(nm == ktab[j].name){
				kind[i] = ktab[j].k;
				break;
			}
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
	u := big (int b[p]) | (big (int b[p+1]) << 8) |
	     (big (int b[p+2]) << 16) | (big (int b[p+3]) << 24);
	if(u >= big 16r80000000)
		u -= big 16r100000000;
	return int u;
}

G: adt {
	names:	array of string;
	vals:	array of JsRead->V;
	n:	int;
};

find(g: ref G, name: string): int
{
	for(i := 0; i < g.n; i++)
		if(g.names[i] == name)
			return i;
	return -1;
}

setg(g: ref G, name: string, v: JsRead->V)
{
	i := find(g, name);
	if(i >= 0){
		g.vals[i] = v;
		return;
	}
	if(g.n >= len g.names){
		nn := array[len g.names * 2] of string;
		nv := array[len g.names * 2] of JsRead->V;
		for(j := 0; j < g.n; j++){
			nn[j] = g.names[j];
			nv[j] = g.vals[j];
		}
		g.names = nn;
		g.vals = nv;
	}
	g.names[g.n] = name;
	g.vals[g.n] = v;
	g.n++;
	gggen++;
}

getg(g: ref G, name: string): JsRead->V
{
	i := find(g, name);
	if(i < 0){
		v: JsRead->V;
		v.tag = JsRead->VUNDEF;
		return v;
	}
	return g.vals[i];
}

mkbig(n: big): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VBIG;
	v.bigv = n;
	return v;
}

bigfrom(b: ref JsRead->Big): big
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

tobigstrict(v: JsRead->V): big
{
	if(v.tag != JsRead->VBIG)
		typethrow("Cannot convert to a BigInt");
	return v.bigv;
}

tobig(v: JsRead->V): big
{
	if(v.tag == JsRead->VBIG)
		return v.bigv;
	if(v.tag == JsRead->VINT)
		return big v.b;
	if(v.tag == JsRead->VBOOL)
		return big v.b;
	if(v.tag == JsRead->VREAL)
		return big int v.r;
	if(v.tag == JsRead->VSTR)
		return strbig(v.s);
	return big 0;
}

# parse a BigInt literal string, keeping values beyond int64 in limbs
strbigv(s: string): JsRead->V
{
	t := trim(s);
	if(t == "")
		return mkbig(big 0);
	neg := 0;
	i := 0;
	if(t[0] == '-' || t[0] == '+'){
		if(t[0] == '-')
			neg = 1;
		i = 1;
	}
	base := 10;
	if(i + 1 < len t && t[i] == '0'){
		c1 := t[i+1];
		if(c1 == 'x' || c1 == 'X'){
			base = 16;
			i += 2;
		}else if(c1 == 'o' || c1 == 'O'){
			base = 8;
			i += 2;
		}else if(c1 == 'b' || c1 == 'B'){
			base = 2;
			i += 2;
		}
	}
	limbs := array[8] of big;
	nl := 1;
	limbs[0] = big 0;
	for(; i < len t; i++){
		c := int t[i];
		d := -1;
		if(c >= '0' && c <= '9')
			d = c - '0';
		else if(c >= 'a' && c <= 'f')
			d = c - 'a' + 10;
		else if(c >= 'A' && c <= 'F')
			d = c - 'A' + 10;
		if(d < 0 || d >= base)
			errthrow(E_SYNTAX, "Cannot convert string to BigInt");
		cc := big d;
		for(j := 0; j < nl; j++){
			t2 := limbs[j] * big base + cc;
			limbs[j] = t2 % big 1000000000;
			cc = t2 / big 1000000000;
		}
		while(cc > big 0){
			if(nl < 8){
				limbs[nl] = cc % big 1000000000;
				nl++;
			}
			cc = cc / big 1000000000;
		}
	}
	lo := limbs[0];
	if(nl > 1)
		lo = lo + limbs[1] * big 1000000000;
	hi := big 0;
	if(nl > 2)
		hi = limbs[2];
	if(nl > 3)
		hi = hi + limbs[3] * big 1000000000;
	v: JsRead->V;
	v.tag = JsRead->VBIG;
	if(hi == big 0){
		if(neg == 0 && lo <= big 9223372036854775807){
			v.bigv = lo;
			return v;
		}
		if(neg != 0 && lo <= big 9223372036854775808){
			v.bigv = -lo;
			return v;
		}
	}
	v.g = wbmk(neg, lo, hi);
	return v;
}

strbig(s: string): big
{
	t := trim(s);
	if(t == "")
		return big 0;
	neg := 0;
	i := 0;
	if(t[0] == '-' || t[0] == '+'){
		if(t[0] == '-')
			neg = 1;
		i = 1;
	}
	base := 10;
	if(i + 1 < len t && t[i] == '0'){
		c1 := t[i+1];
		if(c1 == 'x' || c1 == 'X'){
			base = 16;
			i += 2;
		}else if(c1 == 'o' || c1 == 'O'){
			base = 8;
			i += 2;
		}else if(c1 == 'b' || c1 == 'B'){
			base = 2;
			i += 2;
		}
	}
	n := big 0;
	for(; i < len t; i++){
		c := int t[i];
		d := -1;
		if(c >= '0' && c <= '9')
			d = c - '0';
		else if(c >= 'a' && c <= 'f')
			d = c - 'a' + 10;
		else if(c >= 'A' && c <= 'F')
			d = c - 'A' + 10;
		if(d < 0 || d >= base)
			errthrow(E_SYNTAX, "Cannot convert string to BigInt");
		n = n * big base + big d;
	}
	if(neg)
		n = -n;
	return n;
}

mknull(): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VNULL;
	return v;
}

mkundef(): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VUNDEF;
	return v;
}

mknum(x: real): JsRead->V
{
	if(x == 0.0 && 1.0 / x < 0.0)
		return mkreal(x);
	if(!isnanx(x) && x > -2147483648.0 && x < 2147483648.0){
		n := int x;
		if(real n == x)
			return mkint(n);
	}
	return mkreal(x);
}

mkint(n: int): JsRead->V
{
	v: JsRead->V;
	v.tag = JsRead->VINT;
	v.b = n;
	return v;
}

Frame: adt {
	f:	ref JsRead->Func;
	rr:	ref JsRead->R;
	newt:	JsRead->V;
	pc:	int;
	sp:	int;
	stk:	array of JsRead->V;
	loc:	array of JsRead->V;
	thisv:	JsRead->V;
	env:	array of ref JsRead->Obj;
	cells:	array of ref JsRead->Obj;
	args:	array of JsRead->V;
	argcells:	array of ref JsRead->Obj;
	ncatch:	int;
	pending:	JsRead->V;
	pendingbad:	int;
	genv:	JsRead->V;
	catchsp:	array of int;
	catchpc:	array of int;
};

curfr: ref Frame;
evalparent: ref Frame;
dynstrict: int;

pushv(fr: ref Frame, v: JsRead->V)
{
	if(fr.sp >= len fr.stk)
		vmabort("js: stack overflow");
	fr.stk[fr.sp++] = v;
}

popv(fr: ref Frame): JsRead->V
{
	if(fr.sp <= 0)
		vmabort("js: stack underflow");
	return fr.stk[--fr.sp];
}

topv(fr: ref Frame): JsRead->V
{
	if(fr.sp <= 0)
		vmabort("js: stack underflow");
	return fr.stk[fr.sp-1];
}

isnum(v: JsRead->V): int
{
	return v.tag == JsRead->VINT || v.tag == JsRead->VREAL;
}

numval(v: JsRead->V): real
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_BOX)
		return numval(v.o.pval);
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("cannot convert a Symbol to a number");
	if(v.tag == JsRead->VINT)
		return real v.b;
	if(v.tag == JsRead->VREAL)
		return v.r;
	if(v.tag == JsRead->VNULL)
		return 0.0;
	if(v.tag == JsRead->VBOOL)
		return real v.b;
	if(v.tag == JsRead->VSTR)
		return strnum(v.s);
	if(v.tag == JsRead->VBIG)
		typethrow("Cannot convert a BigInt to a number");
	return infval() - infval();
}

infval(): real
{
	return 1.0e308 * 10.0;
}

nanval(): real
{
	return real(0. / 0.);
}

# Dis compares NaN == NaN as true at run time, so detect it by formatting
isnanx(x: real): int
{
	ts := sys->sprint("%g", x);
	return len ts >= 3 && ts[len ts - 3:] == "NaN";
}

isinfx(x: real): int
{
	if(isnanx(x))
		return 0;
	return x >= infval() || x <= -infval();
}

# string to number: whitespace, sign, digits, fraction, exponent
strnum(s: string): real
{
	t := trim(s);
	if(t == "")
		return 0.0;
	if(t == "Infinity" || t == "+Infinity")
		return infval();
	if(t == "-Infinity")
		return -infval();
	i := 0;
	sign := 1.0;
	if(t[0] == '-' || t[0] == '+'){
		if(t[0] == '-')
			sign = -1.0;
		i = 1;
	}
	if(i + 1 < len t && t[i] == '0' && (t[i+1] == 'x' || t[i+1] == 'X')){
		n := 0.0;
		i += 2;
		seen := 0;
		for(; i < len t; i++){
			c := int t[i];
			d := -1;
			if(c >= '0' && c <= '9')
				d = c - '0';
			else if(c >= 'a' && c <= 'f')
				d = c - 'a' + 10;
			else if(c >= 'A' && c <= 'F')
				d = c - 'A' + 10;
			if(d < 0)
				break;
			n = n * 16.0 + real d;
			seen = 1;
		}
		if(!seen)
			return nanval();
		return sign * n;
	}
	x := 0.0;
	seen := 0;
	for(; i < len t && t[i] >= '0' && t[i] <= '9'; i++){
		x = x * 10.0 + real (int t[i] - '0');
		seen = 1;
	}
	if(i < len t && t[i] == '.'){
		i++;
		scale := 0.1;
		for(; i < len t && t[i] >= '0' && t[i] <= '9'; i++){
			x += real (int t[i] - '0') * scale;
			scale = scale / 10.0;
			seen = 1;
		}
	}
	neg := 0;
	if(seen && i < len t && (t[i] == 'e' || t[i] == 'E')){
		i++;
		if(i < len t && (t[i] == '-' || t[i] == '+')){
			if(t[i] == '-')
				neg = 1;
			i++;
		}
		e := 0;
		se := 0;
		for(; i < len t && t[i] >= '0' && t[i] <= '9'; i++){
			e = e * 10 + int t[i] - '0';
			se = 1;
		}
		if(!se)
			return nanval();
		for(j := 0; j < e; j++)
			if(neg)
				x = x / 10.0;
			else
				x = x * 10.0;
	}
	if(!seen)
		return nanval();
	return sign * x;
}

# numeric property names address array elements
arrayname(name: string): int
{
	if(name == "")
		return -1;
	n := 0;
	for(i := 0; i < len name; i++){
		c := int name[i];
		if(c < '0' || c > '9')
			return -1;
		n = n * 10 + c - '0';
		if(n > 1000000)
			return -1;
	}
	if(len name > 1 && name[0] == '0')
		return -1;
	return n;
}

listpush(o: ref JsRead->Obj, v: JsRead->V)
{
	if(o.nelem >= len o.elems){
		ne := array[len o.elems + 8] of JsRead->V;
		for(i := 0; i < o.nelem; i++)
			ne[i] = o.elems[i];
		o.elems = ne;
	}
	o.elems[o.nelem] = v;
	o.nelem++;
}

listsetat(o: ref JsRead->Obj, i: int, v: JsRead->V)
{
	while(o.nelem < i)
		listpush(o, mkundef());
	if(i < o.nelem)
		o.elems[i] = v;
	else
		listpush(o, v);
}

mkref(name: string, kind: int, idx: int): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_REF;
	o.boxed = name;
	o.refkind = kind;
	o.off = idx;
	return mkobj(o);
}

refset(g: ref G, fr: ref Frame, rv: JsRead->V, val: JsRead->V)
{
	if(rv.tag != JsRead->VOBJ || rv.o.nkind != OK_REF)
		return;
	if(rv.o.refkind == 0)
		setg(g, rv.o.boxed, val);
	else if(rv.o.refkind == 3)
		vrefset(fr, rv.o.off, val);
	else if(rv.o.off >= 0 && rv.o.off < len fr.loc)
		locset(fr, rv.o.off, val);
}

refget(g: ref G, fr: ref Frame, rv: JsRead->V): JsRead->V
{
	if(rv.tag != JsRead->VOBJ || rv.o.nkind != OK_REF)
		return mkundef();
	if(rv.o.refkind == 0)
		return getg(g, rv.o.boxed);
	if(rv.o.refkind == 3)
		return vrefget(fr, rv.o.off);
	if(rv.o.off >= 0 && rv.o.off < len fr.loc)
		return locget(fr, rv.o.off);
	return mkundef();
}

typethrow(msg: string)
{
	errthrow(E_TYPE, msg);
}

errthrow(cls: int, msg: string)
{
	throwval = mkerr(cls, msg);
	raise "js: throw";
}

trealint(x: real): int
{
	n := int x;
	if(real n > x)
		n = n - 1;
	return n;
}

mkboxprim(v: JsRead->V): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_BOX;
	o.pval = v;
	if(v.tag == JsRead->VBOOL)
		o.proto = boolproto;
	else if(v.tag == JsRead->VINT || v.tag == JsRead->VREAL)
		o.proto = numproto;
	else if(v.tag == JsRead->VSTR)
		o.proto = strproto;
	else if(v.tag == JsRead->VBIG && bigproto != nil)
		o.proto = bigproto;
	return mkobj(o);
}

alenv(v: JsRead->V): int
{
	if(v.tag == JsRead->VBOOL)
		return alenv(mkobj(boolproto));
	if(v.tag == JsRead->VINT || v.tag == JsRead->VREAL)
		return alenv(mkobj(numproto));
	if(v.tag == JsRead->VSTR)
		return len v.s;
	if(v.tag == JsRead->VFUNC || v.tag == VNATIVE){
		x := numval(toprim(curg, currr, getprop(v, "length"),
			"number"));
		if(isnanx(x) || x <= 0.0)
			return 0;
		if(x > 2147483647.0)
			return 2147483647;
		return trealint(x);
	}
	if(v.tag == JsRead->VOBJ){
		if(v.o.nkind == OK_LIST){
			if(v.o.tstr == "@@args")
				return v.o.off;
			return v.o.nelem;
		}
		x := numval(toprim(curg, currr, getprop(v, "length"), "number"));
		if(isnanx(x) || x <= 0.0)
			return 0;
		if(x > 2147483647.0)
			return 2147483647;
		return trealint(x);
	}
	return 0;
}

agetv(v: JsRead->V, i: int): JsRead->V
{
	if(v.tag == JsRead->VBOOL)
		return agetv(mkobj(boolproto), i);
	if(v.tag == JsRead->VINT || v.tag == JsRead->VREAL)
		return agetv(mkobj(numproto), i);
	if(v.tag == JsRead->VSTR)
		return mkstr(v.s[i:i+1]);
	if(v.tag == JsRead->VOBJ){
		if(v.o.nkind == OK_LIST){
			if(i >= 0 && i < v.o.nelem)
				return v.o.elems[i];
			return mkundef();
		}
		return getindex(v, mkint(i));
	}
	if(v.tag == JsRead->VFUNC || v.tag == VNATIVE)
		return getprop(v, sys->sprint("%d", i));
	return mkundef();
}

materialize(v: JsRead->V): ref JsRead->Obj
{
	o := newlist();
	n := alenv(v);
	for(i := 0; i < n; i++){
		if(!hasprop(v, sys->sprint("%d", i), 0)){
			setplain(o, holekey(i), mkbool(1));
			listpush(o, mkundef());
			continue;
		}
		listpush(o, getindex(v, mkint(i)));
	}
	return o;
}

arrayreadok(id: int): int
{
	if(id == N_ARR_PUSH || id == N_ARR_POP || id == N_ARR_SPLICE ||
	   id == N_ARR_FILL || id == N_ARR_COPYWITHIN || id == N_ARR_SORT ||
	   id == N_ARR_REVERSE)
		return 0;
	return 1;
}

isnatctor(id: int): int
{
	if(id == N_OBJECT_CTOR || id == N_ARRAY_CTOR || id == N_FUNCTION ||
	   id == N_BOOLEAN || id == N_NUMBER || id == N_STRING ||
	   id == N_DATE_CTOR || id == N_REGEX_CTOR || id == N_ERROR ||
	   id == N_ERROR_CTOR || id == N_MAP_CTOR || id == N_SET_CTOR ||
	   id == N_WEAKMAP_CTOR || id == N_WEAKSET_CTOR ||
	   id == N_PROMISE_CTOR || id == N_ABUF_CTOR || id == N_SAB_CTOR ||
	   id == N_DVIEW_CTOR || id == N_TYPEDARRAY_CTOR ||
	   id == N_BIGINT_CTOR || id == N_SYMBOL || id == N_PROXY_CTOR ||
	   id == N_DS_CTOR || id == N_ADS_CTOR || id == N_SUPERR_CTOR)
		return 1;
	if(id >= N_TA_INT8 && id <= N_TA_BIGUINT64)
		return 1;
	if(id >= N_ERROR && id <= N_URIERROR)
		return 1;
	if(id == N_TD_PDATE_CTOR || id == N_TD_PTIME_CTOR ||
	   id == N_TD_DURATION_CTOR || id == N_TD_INSTANT_CTOR ||
	   id == N_TD_PDT_CTOR || id == N_TD_PYM_CTOR ||
	   id == N_TD_PMD_CTOR || id == N_TD_ZDT_CTOR)
		return 1;
	if(id == N_LOCALE_CTOR || id == N_DTF_CTOR || id == N_NF_CTOR ||
	   id == N_COLL_CTOR || id == N_PLURAL_CTOR || id == N_LIST_CTOR ||
	   id == N_RTF_CTOR || id == N_SEG_CTOR || id == N_DISP_CTOR ||
	   id == N_DUR_CTOR)
		return 1;
	return 0;
}

namifyproto(o: ref JsRead->Obj)
{
	if(o == nil)
		return;
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].val.tag == VNATIVE)
			nat(o.props[i].name, o.props[i].val.b);
}

iterstep(src: JsRead->V): (JsRead->V, int)
{
	nv := getprop(src, "next");
	if(nv.tag != JsRead->VFUNC && nv.tag != VNATIVE)
		return (mkundef(), 1);
	res := callv(curg, currr, nv, src, nil);
	if(res.tag != JsRead->VOBJ)
		return (mkundef(), 1);
	return (getprop(res, "value"), truthy(getprop(res, "done")));
}

mkiterwrap(mode: int, src: JsRead->V, cb: JsRead->V, n: int): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_ITER;
	o.etype = mode;
	o.pval = src;
	o.gfn = cb;
	o.nelem = n;
	o.off = 0;
	return mkobj(o);
}

itercollect(src: JsRead->V, lim: int): ref JsRead->Obj
{
	out := newlist();
	for(k := 0; k < lim; k++){
		(v, done) := iterstep(src);
		if(done)
			break;
		listpush(out, v);
	}
	return out;
}

mathpow(x: real, n: int): real
{
	r := 1.0;
	for(i := 0; i < n; i++)
		r = r * x;
	return r;
}

pow2(n: int): real
{
	x := 1.0;
	i: int;
	if(n >= 0)
		for(i = 0; i < n; i++)
			x = x * 2.0;
	else
		for(i = 0; i < -n; i++)
			x = x / 2.0;
	return x;
}

bits64(u: big): real
{
	sign := 1.0;
	if((u >> 63) != big 0)
		sign = -1.0;
	e := int ((u >> 52) & big 16r7FF);
	m := u & big 16rFFFFFFFFFFFFF;
	if(e == 0)
		return sign * real m * pow2(-1074);
	if(e == 2047){
		if(m != big 0)
			return infval() - infval();
		return sign * infval();
	}
	return sign * (1.0 + real m * pow2(-52)) * pow2(e - 1023);
}

bits32(u: big): real
{
	sign := 1.0;
	if((u & big 16r80000000) != big 0)
		sign = -1.0;
	e := int ((u >> 23) & big 16rFF);
	m := int (u & big 16r7FFFFF);
	if(e == 0)
		return sign * real m * pow2(-149);
	if(e == 255){
		if(m != 0)
			return infval() - infval();
		return sign * infval();
	}
	return sign * (1.0 + real m * pow2(-23)) * pow2(e - 127);
}

enc64(x: real): big
{
	sign: big;
	sign = big 0;
	y := x;
	if(y < 0.0){
		sign = big 1 << 63;
		y = -y;
	}
	if(y == 0.0){
		if(1.0 / x < 0.0)
			return big 1 << 63;
		return big 0;
	}
	if(isinfx(y))
		return sign | (big 16r7FF << 52);
	if(isnanx(y))
		return (big 16r7FF << 52) | (big 1 << 51);
	e := 0;
	for(; y >= 2.0; y = y / 2.0)
		e++;
	for(; y < 1.0; y = y * 2.0)
		e--;
	frac := y - 1.0;
	m := big 0;
	for(k := 0; k < 52; k++){
		frac = frac * 2.0;
		m = m << 1;
		if(frac >= 1.0){
			m = m | big 1;
			frac = frac - 1.0;
		}
	}
	if(frac >= 0.5)
		m = m + big 1;
	if(m >= big 1 << 52){
		m = big 0;
		e++;
	}
	if(e < -1022){
		# subnormal: shift the mantissa down
		m = m >> (-1022 - e);
		return sign | m;
	}
	return sign | (big (e + 1023) << 52) | m;
}

enc32(x: real): big
{
	sign: big;
	sign = big 0;
	y := x;
	if(y < 0.0){
		sign = big 16r80000000;
		y = -y;
	}
	if(y == 0.0){
		if(1.0 / x < 0.0)
			return big 16r80000000;
		return big 0;
	}
	if(isinfx(y))
		return sign | big 16r7F800000;
	if(isnanx(y))
		return big 16r7FC00000;
	e := 0;
	for(; y >= 2.0; y = y / 2.0)
		e++;
	for(; y < 1.0; y = y * 2.0)
		e--;
	frac := y - 1.0;
	m := 0;
	for(k := 0; k < 23; k++){
		frac = frac * 2.0;
		m = m << 1;
		if(frac >= 1.0){
			m = m | 1;
			frac = frac - 1.0;
		}
	}
	if(frac >= 0.5)
		m = m + 1;
	if(m >= 1 << 23){
		m = 0;
		e++;
	}
	if(e < -126){
		m = m >> (-126 - e);
		return sign | big m;
	}
	return sign | (big (e + 127) << 23) | big m;
}

dvget(d: ref JsRead->Obj, at: int, nb: int, le: int): big
{
	u := big 0;
	for(i := 0; i < nb; i++){
		k := at + i;
		b := big int numval(d.elems[k]);
		if(le)
			u = u | (b << (8 * i));
		else
			u = (u << 8) | b;
	}
	return u;
}

dvset(d: ref JsRead->Obj, at: int, nb: int, le: int, u: big)
{
	for(i := 0; i < nb; i++){
		b := int ((u >> (8 * i)) & big 16rFF);
		if(le)
			d.elems[at + i] = mkint(b);
		else
			d.elems[at + nb - 1 - i] = mkint(b);
	}
}

# typed array views share canonical little-endian byte storage on the buffer
tabytesof(b: ref JsRead->Obj)
{
	if(b.elems == nil){
		b.elems = array[b.off] of JsRead->V;
		for(i1 := 0; i1 < b.off; i1++)
			b.elems[i1] = mkint(0);
		b.takind = 0;
		b.etype = b.off;
	}else if(b.takind != 0){
		old := b.elems;
		ok := b.takind;
		cnt := b.etype;
		nb := tabytes(ok);
		b.elems = array[cnt * nb] of JsRead->V;
		for(i2 := 0; i2 < cnt * nb; i2++)
			b.elems[i2] = mkint(0);
		b.takind = 0;
		b.etype = cnt * nb;
		for(i3 := 0; i3 < cnt; i3++)
			taenc1(b, i3 * nb, ok, old[i3]);
	}
}

tadec1(b: ref JsRead->Obj, off: int, k: int): JsRead->V
{
	if(k == TA_FLOAT64)
		return mkreal(bits64(dvget(b, off, 8, 1)));
	if(k == TA_FLOAT32)
		return mkreal(bits32(dvget(b, off, 4, 1)));
	if(k == TA_BIGINT64 || k == TA_BIGUINT64)
		return mkbig(dvget(b, off, 8, 1));
	u := dvget(b, off, tabytes(k), 1);
	if(k == TA_INT8 && u >= big 128)
		u = u - big 256;
	else if(k == TA_INT16 && u >= big 32768)
		u = u - big 65536;
	else if(k == TA_INT32 && u >= big 16r80000000)
		u = u - big 16r100000000;
	if(k == TA_UINT32 && u >= big 2147483648)
		return mkreal(real u);
	return mkint(int u);
}

taenc1(b: ref JsRead->Obj, off: int, k: int, val: JsRead->V)
{
	if(k == TA_FLOAT64){
		dvset(b, off, 8, 1, enc64(numval(val)));
		return;
	}
	if(k == TA_FLOAT32){
		dvset(b, off, 4, 1, enc32(numval(val)));
		return;
	}
	if(k == TA_BIGINT64 || k == TA_BIGUINT64){
		dvset(b, off, 8, 1, tobig(val));
		return;
	}
	v := tacoerce(k, val);
	bv := big (int numval(v));
	if(k == TA_UINT32)
		bv = bv & big 16rFFFFFFFF;
	dvset(b, off, tabytes(k), 1, bv);
}

tasynco(o: ref JsRead->Obj)
{
	if(o.takind == 0)
		return;
	b := tahasbuf(o);
	if(b == nil)
		return;
	nb := tabytes(o.takind);
	for(i := 0; i < o.nelem; i++)
		taenc1(b, o.off + i * nb, o.takind, o.elems[i]);
}

tahasbuf(o: ref JsRead->Obj): ref JsRead->Obj
{
	if(o.takind == 0 || o.pval.tag != JsRead->VOBJ ||
	   o.pval.o.nkind != OK_ABUF)
		return nil;
	b := o.pval.o;
	if(b.elems == nil || b.takind != 0)
		return nil;
	return b;
}

isbuiltinproto(o: ref JsRead->Obj): int
{
	if(o == nil)
		return 0;
	if(tdpro != nil)
		for(i := 0; i < len tdpro; i++)
			if(o == tdpro[i])
				return 1;
	return o == objproto || o == arrproto || o == funcproto ||
	       o == strproto || o == dateproto || o == boolproto ||
	       o == numproto || o == mapproto || o == setproto ||
	       o == promiseproto || o == iterproto || o == taproto ||
	       o == abufproto;
}

collect_forin(v: JsRead->V, out: ref JsRead->Obj, depth: int)
{
	i: int;
	if(depth > 8)
		return;
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_PROXY){
		ks := objkeys(v.o);
		for(i = 0; i < ks.nelem; i++)
			listpush(out, ks.elems[i]);
		return;
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_GLOBAL){
		for(i = 0; i < curg.n; i++)
			listpush(out, mkstr(curg.names[i]));
		return;
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_LIST){
		for(i = 0; i < v.o.nelem; i++){
			if(hasplain(v.o, holekey(i)))
				continue;
			ek := elemkey(i);
			if(hasplain(v.o, ek) &&
			   (pfget(v.o, ek) & P_NONENUM) != 0)
				continue;
			listpush(out, mkstr(sys->sprint("%d", i)));
		}
		for(i = 0; i < v.o.nprop; i++){
			nm := v.o.props[i].name;
			if(len nm >= 2 && nm[0:2] == "@@")
				continue;
			if((v.o.props[i].flags & 1) == 0)
				listpush(out, mkstr(nm));
		}
		if(v.o.proto != nil && !isbuiltinproto(v.o.proto))
			collect_forin(mkobj(v.o.proto), out, depth + 1);
		return;
	}
	if(v.tag == JsRead->VSTR){
		for(i = 0; i < len v.s; i++)
			listpush(out, mkstr(sys->sprint("%d", i)));
		return;
	}
	if(v.tag == JsRead->VOBJ){
		if(v.o.nkind != OK_PLAIN){
			if(v.o.proto != nil && !isbuiltinproto(v.o.proto))
				collect_forin(mkobj(v.o.proto), out, depth + 1);
			return;
		}
		for(i = 0; i < v.o.nprop; i++){
			skip := 0;
			nm := v.o.props[i].name;
			if((v.o.props[i].flags & 1) != 0 || (len nm >= 2 && nm[0:2] == "@@"))
				skip = 1;
			for(j := 0; j < out.nelem; j++)
				if(strval(out.elems[j]) == nm)
					skip = 1;
			if(!skip)
				listpush(out, mkstr(nm));
		}
		if(v.o.proto != nil && !isbuiltinproto(v.o.proto))
			collect_forin(mkobj(v.o.proto), out, depth + 1);
	}
}

gobjref(): ref JsRead->Obj
{
	return curgobj;
}

natdelbit(id: int, name: string): int
{
	if(name == "name")
		return 1;
	if(name == "length")
		return 2;
	if(name == "prototype")
		return 4;
	return 0;
}

isnatdel(id: int, name: string): int
{
	b := natdelbit(id, name);
	if(b == 0 || id < 0 || id >= len natdel)
		return 0;
	return (natdel[id] & b) != 0;
}

isnatgone(id: int, name: string): int
{
	if(id < 0 || nativeprops == nil || id >= len nativeprops ||
	   nativeprops[id] == nil)
		return 0;
	return getplain(nativeprops[id], "@@gone:" + name).tag !=
		JsRead->VUNDEF;
}

isgoney(f: ref JsRead->Func, name: string): int
{
	return getfprop(f, "@@gone_" + name).tag != JsRead->VUNDEF;
}

delprop(ov: JsRead->V, key: JsRead->V): int
{
	kn := propekey(key);
	if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_PROXY){
		tr := proxytrap(ov, "deleteProperty");
		if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
			two := array[2] of JsRead->V;
			two[0] = ov.o.pval;
			two[1] = mkstr(kn);
			db := truthy(callv(curg, currr, tr, ov.o.gfn, two));
			if(db){
				tv := ov.o.pval;
				if(inv_own(tv, kn) &&
				   ((inv_flags(tv, kn) & P_NONCONF) != 0 ||
				    inv_frozen(tv)))
					typethrow("proxy delete invariant");
			}
			return db;
		}
		return delprop(ov.o.pval, key);
	}
	if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_PLAIN){
		o := ov.o;
		n := 0;
		found := 0;
		for(i := 0; i < o.nprop; i++)
			if(o.props[i].name == kn && (o.props[i].flags & P_NONCONF) != 0)
				return 0;
		for(i = 0; i < o.nprop; i++){
			if(o.props[i].name == kn)
				found = 1;
			else{
				o.props[n] = o.props[i];
				n++;
			}
		}
		o.nprop = n;
		return 1;
	}
	if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_BOUND){
		if(kn == "name" || kn == "length"){
			setplain(ov.o, "@@gone_" + kn, mkbool(1));
			return 1;
		}
		n := 0;
		found := 0;
		for(j := 0; j < ov.o.nprop; j++)
			if(ov.o.props[j].name == kn)
				found = 1;
			else{
				ov.o.props[n] = ov.o.props[j];
				n++;
			}
		ov.o.nprop = n;
		return found;
	}
	if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_LIST){
		o := ov.o;
		if(len kn > len HOLEKEY && kn[0:len HOLEKEY] == HOLEKEY){
			n := 0;
			for(j := 0; j < o.nprop; j++)
				if(o.props[j].name != kn){
					o.props[n] = o.props[j];
					n++;
				}
			o.nprop = n;
			return 1;
		}
		i := arrayname(kn);
		if(i >= 0 && o.takind != 0){
			if(i < o.nelem && tasetok(o, i) != 0)
				return 0;
			return 1;
		}
		if(i >= 0){
			ek := elemkey(i);
			if(hasplain(o, ek) && (pfget(o, ek) & P_NONCONF) != 0)
				return 0;
			if(!hasplain(o, ek) && o.frozen == 1)
				return 0;
			n := 0;
			for(j := 0; j < o.nprop; j++)
				if(o.props[j].name != ek){
					o.props[n] = o.props[j];
					n++;
				}
			o.nprop = n;
			if(i < o.nelem){
				o.elems[i] = mkundef();
				setplain(o, holekey(i), mkbool(1));
			}
			return 1;
		}
		if(kn == "length"){
			if(o.tstr == "@@args"){
				setplain(o, "@@gone_length", mkbool(1));
				return 1;
			}
			return 0;
		}
		n := 0;
		found := 0;
		for(j := 0; j < o.nprop; j++)
			if(o.props[j].name == kn){
				if((o.props[j].flags & P_NONCONF) != 0)
					return 0;
				found = 1;
			}else{
				o.props[n] = o.props[j];
				n++;
			}
		o.nprop = n;
		return 1;
	}
	if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_GLOBAL){
		gi := find(curg, kn);
		if(gi < 0)
			return 1;
		gggen++;
		for(; gi + 1 < curg.n; gi++){
			curg.names[gi] = curg.names[gi+1];
			curg.vals[gi] = curg.vals[gi+1];
		}
		curg.n--;
		return 1;
	}
	if(ov.tag == JsRead->VFUNC){
		n := 0;
		found := 0;
		for(i := 0; i < ov.f.nprop; i++)
			if(ov.f.props[i].name == kn && (ov.f.props[i].flags & P_NONCONF) != 0)
				return 0;
		for(i = 0; i < ov.f.nprop; i++){
			if(ov.f.props[i].name == kn)
				found = 1;
			else{
				ov.f.props[n] = ov.f.props[i];
				n++;
			}
		}
		ov.f.nprop = n;
		if(found)
			return 1;
		b := natdelbit(0, kn);
		if(b == 0)
			return 1;
		setfprop(ov.f, "@@gone_" + kn, mkbool(1));
		return 1;
	}
	if(ov.tag == VNATIVE){
		if(kn == "prototype" && isnatctor(ov.b))
			return 0;
		if(ov.b >= 0 && ov.b < len nativeprops &&
		   nativeprops[ov.b] != nil){
			o := nativeprops[ov.b];
			for(i := 0; i < o.nprop; i++)
				if(o.props[i].name == kn &&
				   (o.props[i].flags & P_NONCONF) != 0)
					return 0;
			n := 0;
			found := 0;
			for(i = 0; i < o.nprop; i++)
				if(o.props[i].name == kn)
					found = 1;
				else{
					o.props[n] = o.props[i];
					n++;
				}
			if(found){
				o.nprop = n;
				if(natdelbit(ov.b, kn) == 0)
					setplain(o, "@@gone:" + kn,
						mkbool(1));
				return 1;
			}
		}
		b := natdelbit(ov.b, kn);
		if(b == 0){
			if(ov.b >= 0 && ov.b < len nativeprops)
				setplain(getnatprop(ov.b),
					"@@gone:" + kn, mkbool(1));
			return 1;
		}
		if(ov.b >= 0 && ov.b < len natdel)
			natdel[ov.b] = natdel[ov.b] | b;
		return 1;
	}
	return 1;
}

proxyrev(p: JsRead->V)
{
	if(p.tag == JsRead->VOBJ && p.o.nkind == OK_PROXY && p.o.refkind != 0)
		typethrow("proxy has been revoked");
}

inv_own(tv: JsRead->V, name: string): int
{
	if(tv.tag == JsRead->VOBJ){
		if(tv.o.nkind == OK_LIST){
			i := arrayname(name);
			if(i >= 0){
				if(hasplain(tv.o, holekey(i)))
					return 0;
				if(i < tv.o.nelem)
					return 1;
				return hasplain(tv.o, elemkey(i));
			}
		}
		return hasplain(tv.o, name);
	}
	if(tv.tag == JsRead->VFUNC){
		if(name == "length" || name == "name" ||
		   name == "prototype")
			return !isgoney(tv.f, name);
		return getfprop(tv.f, name).tag != JsRead->VUNDEF;
	}
	return 0;
}

inv_flags(tv: JsRead->V, name: string): int
{
	if(tv.tag == JsRead->VOBJ){
		if(tv.o.nkind == OK_LIST){
			i := arrayname(name);
			if(i >= 0){
				ek := elemkey(i);
				if(hasplain(tv.o, ek))
					return pfget(tv.o, ek);
				if(i < tv.o.nelem)
					return 0;
				return 0;
			}
		}
		return pfget(tv.o, name);
	}
	if(tv.tag == JsRead->VFUNC && (name == "name" ||
	   name == "length"))
		return P_NONWRITE;
	return 0;
}

inv_get(tv: JsRead->V, name: string): JsRead->V
{
	if(tv.tag == JsRead->VOBJ){
		if(tv.o.nkind == OK_LIST){
			i := arrayname(name);
			if(i >= 0){
				ek := elemkey(i);
				if(hasplain(tv.o, ek))
					return getplain(tv.o, ek);
				if(i < tv.o.nelem)
					return tv.o.elems[i];
				return mkundef();
			}
		}
		return getplain(tv.o, name);
	}
	if(tv.tag == JsRead->VFUNC)
		return getfprop(tv.f, name);
	return mkundef();
}

inv_frozen(tv: JsRead->V): int
{
	if(tv.tag == JsRead->VOBJ)
		return tv.o.frozen != 0;
	return 0;
}

proxy_desc(ov: JsRead->V, kn: string): JsRead->V
{
	tr := proxytrap(ov, "getOwnPropertyDescriptor");
	if(tr.tag != JsRead->VFUNC && tr.tag != VNATIVE){
		if(ov.o.pval.tag == JsRead->VOBJ &&
		   ov.o.pval.o.nkind == OK_PROXY)
			return proxy_desc(ov.o.pval, kn);
		two0 := array[2] of JsRead->V;
		two0[0] = ov.o.pval;
		two0[1] = mkstr(kn);
		return native(N_OBJ_DESC, curg, currr, mkundef(),
			two0);
	}
	two := array[2] of JsRead->V;
	two[0] = ov.o.pval;
	two[1] = mkstr(kn);
	rv := callv(curg, currr, tr, ov.o.gfn, two);
	tv := ov.o.pval;
	if(rv.tag == JsRead->VUNDEF || rv.tag == JsRead->VNULL){
		if(inv_own(tv, kn) &&
		   ((inv_flags(tv, kn) & P_NONCONF) != 0 ||
		    inv_frozen(tv)))
			typethrow("proxy getOwnPropertyDescriptor invariant");
		return mkundef();
	}
	if(rv.tag != JsRead->VOBJ ||
	   rv.o.nkind == OK_SYMBOL)
		typethrow("proxy descriptor is not an object");
	rconf := 0;
	if(getprop(rv, "configurable").tag != JsRead->VUNDEF &&
	   !truthy(getprop(rv, "configurable")))
		rconf = 1;
	if(inv_own(tv, kn)){
		fl := inv_flags(tv, kn);
		tconf := (fl & P_NONCONF) != 0;
		if(rconf && !tconf)
			typethrow("proxy descriptor invariant");
		if(tconf){
			if(!rconf)
				typethrow("proxy descriptor invariant");
			if(getprop(rv, "enumerable").tag !=
			   JsRead->VUNDEF &&
			   truthy(getprop(rv, "enumerable")) !=
			   ((fl & P_NONENUM) == 0))
				typethrow("proxy descriptor invariant");
			raw := inv_get(tv, kn);
			if(raw.tag == JsRead->VOBJ &&
			   raw.o.nkind == OK_ACCESSOR){
				if(getprop(rv, "get").tag !=
				   JsRead->VUNDEF &&
				   !sameval(getprop(rv, "get"),
				    raw.o.gfn))
					typethrow("proxy descriptor invariant");
				if(getprop(rv, "set").tag !=
				   JsRead->VUNDEF &&
				   !sameval(getprop(rv, "set"),
				    raw.o.sfn))
					typethrow("proxy descriptor invariant");
			}else if((fl & P_NONWRITE) != 0){
				if(getprop(rv, "writable").tag !=
				   JsRead->VUNDEF &&
				   truthy(getprop(rv, "writable")))
					typethrow("proxy descriptor invariant");
				if(getprop(rv, "value").tag !=
				   JsRead->VUNDEF &&
				   !sameval(getprop(rv, "value"),
				    raw))
					typethrow("proxy descriptor invariant");
			}
		}
	}else{
		if(inv_frozen(tv))
			typethrow("proxy descriptor invariant");
		if(rconf)
			typethrow("proxy descriptor invariant");
	}
	return rv;
}

proxy_getproto(ov: JsRead->V): JsRead->V
{
	tr := proxytrap(ov, "getPrototypeOf");
	if(tr.tag != JsRead->VFUNC && tr.tag != VNATIVE){
		if(ov.o.pval.tag == JsRead->VOBJ &&
		   ov.o.pval.o.nkind == OK_PROXY)
			return proxy_getproto(ov.o.pval);
		one0 := array[1] of JsRead->V;
		one0[0] = ov.o.pval;
		return native(N_OBJ_PROTO, curg, currr, mkundef(),
			one0);
	}
	one := array[1] of JsRead->V;
	one[0] = ov.o.pval;
	rv := callv(curg, currr, tr, ov.o.gfn, one);
	if((rv.tag != JsRead->VOBJ && rv.tag != JsRead->VFUNC &&
	    rv.tag != JsRead->VNULL) ||
	   (rv.tag == JsRead->VOBJ && rv.o.nkind == OK_SYMBOL))
		typethrow("proxy getPrototypeOf must return an object or null");
	tv := ov.o.pval;
	if(inv_frozen(tv)){
		tp: JsRead->V;
		if(tv.tag == JsRead->VOBJ){
			if(tv.o.proto != nil)
				tp = mkobj(tv.o.proto);
			else if(tv.o.nullproto != 0)
				tp = mknull();
			else
				tp = mkobj(objproto);
		}else if(tv.tag == JsRead->VFUNC || tv.tag == VNATIVE)
			tp = mkobj(funcproto);
		else
			tp = mkobj(objproto);
		if(!sameval(rv, tp))
			typethrow("proxy getPrototypeOf invariant");
	}
	return rv;
}

proxy_define(ov: JsRead->V, key: string, dsc: ref JsRead->Obj,
             dobj: JsRead->V)
{
	tr := proxytrap(ov, "defineProperty");
	if(tr.tag != JsRead->VFUNC && tr.tag != VNATIVE){
		if(ov.o.pval.tag == JsRead->VOBJ &&
		   ov.o.pval.o.nkind == OK_PROXY){
			proxy_define(ov.o.pval, key, dsc, dobj);
			return;
		}
		if(ov.o.pval.tag == JsRead->VOBJ)
			defpropobj(ov.o.pval.o, key, dsc);
		else if(ov.o.pval.tag == JsRead->VFUNC)
			defpropfun(ov.o.pval.f, key, dsc);
		return;
	}
	three := array[3] of JsRead->V;
	three[0] = ov.o.pval;
	three[1] = mkstr(key);
	three[2] = dobj;
	if(!truthy(callv(curg, currr, tr, ov.o.gfn, three))){
		defok = 0;
		return;
	}
	tv := ov.o.pval;
	if(inv_own(tv, key)){
		fl := inv_flags(tv, key);
		raw := inv_get(tv, key);
		isacc := raw.tag == JsRead->VOBJ &&
			raw.o.nkind == OK_ACCESSOR;
		if(dhas(dsc, "configurable") &&
		   !truthy(dget(dsc, "configurable")) &&
		   (fl & P_NONCONF) == 0)
			typethrow("proxy defineProperty invariant");
		if((fl & P_NONCONF) != 0){
			if(dhas(dsc, "configurable") &&
			   truthy(dget(dsc, "configurable")))
				typethrow("proxy defineProperty invariant");
			if(dhas(dsc, "enumerable") &&
			   truthy(dget(dsc, "enumerable")) !=
			   ((fl & P_NONENUM) == 0))
				typethrow("proxy defineProperty invariant");
			if(isacc){
				if(dhas(dsc, "get") &&
				   !sameval(raw.o.gfn,
				    dget(dsc, "get")))
					typethrow("proxy defineProperty invariant");
				if(dhas(dsc, "set") &&
				   !sameval(raw.o.sfn,
				    dget(dsc, "set")))
					typethrow("proxy defineProperty invariant");
			}else if((fl & P_NONWRITE) != 0){
				if(dhas(dsc, "writable") &&
				   truthy(dget(dsc, "writable")))
					typethrow("proxy defineProperty invariant");
				if(dhas(dsc, "value") &&
				   !sameval(dget(dsc, "value"), raw))
					typethrow("proxy defineProperty invariant");
			}else if(dhas(dsc, "writable") &&
			   !truthy(dget(dsc, "writable")))
				typethrow("proxy defineProperty invariant");
		}
	}else{
		if(inv_frozen(tv))
			typethrow("proxy defineProperty invariant");
		if(dhas(dsc, "configurable") &&
		   !truthy(dget(dsc, "configurable")))
			typethrow("proxy defineProperty invariant");
	}
}

proxy_isext(ov: JsRead->V): JsRead->V
{
	tr := proxytrap(ov, "isExtensible");
	tv := ov.o.pval;
	if((tr.tag != JsRead->VFUNC && tr.tag != VNATIVE) &&
	   tv.tag == JsRead->VOBJ && tv.o.nkind == OK_PROXY)
		return proxy_isext(tv);
	actual := 1;
	if(tv.tag == JsRead->VOBJ)
		actual = tv.o.frozen == 0;
	if(tr.tag != JsRead->VFUNC && tr.tag != VNATIVE)
		return mkbool(actual);
	res := 1;
	one := array[1] of JsRead->V;
	one[0] = ov.o.pval;
	res = truthy(callv(curg, currr, tr, ov.o.gfn, one));
	if((res != 0) != (actual != 0))
		typethrow("proxy isExtensible invariant");
	return mkbool(res);
}

proxy_prevent(ov: JsRead->V): JsRead->V
{
	tr := proxytrap(ov, "preventExtensions");
	if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
		one := array[1] of JsRead->V;
		one[0] = ov.o.pval;
		if(!truthy(callv(curg, currr, tr, ov.o.gfn, one)))
			return mkbool(0);
		tv := ov.o.pval;
		if(tv.tag != JsRead->VOBJ || tv.o.frozen == 0)
			typethrow("proxy preventExtensions invariant");
		return mkbool(1);
	}
	tv := ov.o.pval;
	if(tv.tag == JsRead->VOBJ && tv.o.nkind == OK_PROXY)
		return proxy_prevent(tv);
	if(tv.tag == JsRead->VOBJ)
		tv.o.frozen = 3;
	return mkbool(1);
}

proxy_setproto(ov: JsRead->V, pv: JsRead->V): JsRead->V
{
	tr := proxytrap(ov, "setPrototypeOf");
	if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
		two := array[2] of JsRead->V;
		two[0] = ov.o.pval;
		two[1] = pv;
		if(!truthy(callv(curg, currr, tr, ov.o.gfn, two)))
			return mkbool(0);
		tv := ov.o.pval;
		ext := 1;
		if(tv.tag == JsRead->VOBJ && tv.o.nkind == OK_PROXY)
			ext = truthy(proxy_isext(tv));
		else if(tv.tag == JsRead->VOBJ)
			ext = tv.o.frozen == 0;
		if(ext == 0){
			cur: JsRead->V;
			if(tv.tag == JsRead->VOBJ &&
			   tv.o.nkind == OK_PROXY)
				cur = proxy_getproto(tv);
			else if(tv.tag == JsRead->VOBJ){
				if(tv.o.proto != nil)
					cur = mkobj(tv.o.proto);
				else if(tv.o.nullproto != 0)
					cur = mknull();
				else
					cur = mkobj(objproto);
			}else
				cur = mkobj(objproto);
			if(!sameval(pv, cur))
				typethrow("proxy setPrototypeOf invariant");
		}
		return mkbool(1);
	}
	tv := ov.o.pval;
	if(tv.tag == JsRead->VOBJ && tv.o.nkind == OK_PROXY)
		return proxy_setproto(tv, pv);
	if(tv.tag != JsRead->VOBJ)
		return mkbool(1);
	if(tv.o.frozen != 0){
		cur := mknull();
		if(tv.o.proto != nil)
			cur = mkobj(tv.o.proto);
		else if(tv.o.nullproto == 0)
			cur = mkobj(objproto);
		if(!sameval(pv, cur))
			return mkbool(0);
		return mkbool(1);
	}
	if(pv.tag == JsRead->VNULL){
		tv.o.nullproto = 1;
		tv.o.proto = nil;
	}else if(pv.tag == JsRead->VOBJ){
		tv.o.proto = pv.o;
		tv.o.nullproto = 0;
	}else
		typethrow("prototype must be an object or null");
	return mkbool(1);
}

# ordinary [[SetPrototypeOf]]; returns 1 on success, 0 on rejected change
setslot(o: ref JsRead->Obj, pv: JsRead->V): int
{
	if(pv.tag == JsRead->VNULL){
		if(o.frozen != 0 && !(o.proto == nil && o.nullproto != 0))
			return 0;
		o.nullproto = 1;
		o.proto = nil;
		return 1;
	}
	if(pv.tag != JsRead->VOBJ && pv.tag != JsRead->VFUNC &&
	   pv.tag != VNATIVE)
		typethrow("prototype must be an object or null");
	if(o.frozen != 0){
		cur: ref JsRead->Obj;
		cur = nil;
		if(o.nullproto != 0)
			cur = nil;
		else if(o.proto != nil)
			cur = o.proto;
		else
			cur = objproto;
		if(cur != pv.o)
			return 0;
	}
	o.proto = pv.o;
	o.nullproto = 0;
	return 1;
}

# OrdinarySet(target, P, V, Receiver=proxy) when the set trap is absent
proxy_ordinary_set(pv: JsRead->V, name: string, val: JsRead->V): int
{
	tv := pv.o.pval;
	# inherited/own accessor on the target chain: call its setter with receiver
	q: ref JsRead->Obj;
	q = nil;
	if(tv.tag == JsRead->VOBJ)
		q = tv.o;
	for(d := 0; d < 32 && q != nil; d++){
		if(hasplain(q, name)){
			raw := getplain(q, name);
			if(raw.tag == JsRead->VOBJ &&
			   raw.o.nkind == OK_ACCESSOR){
				if(raw.o.sfn.tag == JsRead->VFUNC ||
				   raw.o.sfn.tag == VNATIVE){
					one := array[1] of JsRead->V;
					one[0] = val;
					callv(curg, currr, raw.o.sfn, pv,
						one);
					return 1;
				}
				return 0;
			}
			if((pfget(q, name) & P_NONWRITE) != 0)
				return 0;
			break;
		}
		q = q.proto;
	}
	# receiver.[[GetOwnProperty]], then [[DefineOwnProperty]]
	exist := proxy_desc(pv, name);
	dsc := ref JsRead->Obj;
	dsc.nkind = OK_PLAIN;
	setplain(dsc, "value", val);
	dobj := ref JsRead->Obj;
	dobj.nkind = OK_PLAIN;
	setplain(dobj, "value", val);
	if(exist.tag != JsRead->VOBJ){
		setplain(dsc, "writable", mkbool(1));
		setplain(dsc, "enumerable", mkbool(1));
		setplain(dsc, "configurable", mkbool(1));
		setplain(dobj, "writable", mkbool(1));
		setplain(dobj, "enumerable", mkbool(1));
		setplain(dobj, "configurable", mkbool(1));
	}
	defok = 1;
	{
		proxy_define(pv, name, dsc, mkobj(dobj));
	} exception ex {
	"js: throw" =>
		return 0;
	* =>
		raise ex;
	}
	return defok;
}

proxytrap(p: JsRead->V, name: string): JsRead->V
{
	if(p.tag != JsRead->VOBJ || p.o.nkind != OK_PROXY)
		return mkundef();
	proxyrev(p);
	h := p.o.gfn;
	if(h.tag != JsRead->VOBJ)
		return mkundef();
	tr := getprop(h, name);
	if(tr.tag == JsRead->VUNDEF || tr.tag == JsRead->VNULL)
		return mkundef();
	if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE ||
	   (tr.tag == JsRead->VOBJ && tr.o.nkind == OK_BOUND))
		return tr;
	typethrow("proxy trap is not a function");
	return mkundef();
}

# [[HasProperty]] through the prototype chain and proxy traps
hasprop(v: JsRead->V, name: string, depth: int): int
{
	if(depth > 32)
		return 0;
	if(v.tag == JsRead->VOBJ && v.o.isns != 0)
		return hasplain(v.o, name);
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_PROXY){
		tr := proxytrap(v, "has");
		if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
			two := array[2] of JsRead->V;
			two[0] = v.o.pval;
			two[1] = mkstr(name);
			hb := truthy(callv(curg, currr, tr, v.o.gfn, two));
			if(!hb){
				tv := v.o.pval;
				if(inv_own(tv, name) &&
				   ((inv_flags(tv, name) & P_NONCONF) != 0 ||
				    inv_frozen(tv)))
					typethrow("proxy has invariant");
			}
			return hb;
		}
		return hasprop(v.o.pval, name, depth + 1);
	}
	if(v.tag == JsRead->VBOOL)
		return hasprop(mkobj(boolproto), name, depth + 1);
	if(v.tag == JsRead->VINT || v.tag == JsRead->VREAL)
		return hasprop(mkobj(numproto), name, depth + 1);
	if(v.tag == JsRead->VSTR){
		if(name == "length")
			return 1;
		i := arrayname(name);
		return i >= 0 && i < len v.s;
	}
	if(v.tag == JsRead->VFUNC || v.tag == VNATIVE)
		return getprop(v, name).tag != JsRead->VUNDEF;
	if(v.tag == JsRead->VOBJ){
		if(v.o.nkind == OK_LIST){
			if(name == "length" &&
			   !(v.o.tstr == "@@args" &&
			     hasplain(v.o, "@@gone_length")))
				return 1;
			if(v.o.takind != 0 && tacanon(name) != 0){
				if(tacanon(name) > 0){
					ii0 := arrayname(name);
					if(ii0 >= 0 && ii0 < v.o.nelem &&
					   tasetok(v.o, ii0) != 0)
						return 1;
				}
				return 0;
			}
			i := arrayname(name);
			if(i >= 0){
				if(v.o.takind != 0){
					if(i < v.o.nelem &&
					   tasetok(v.o, i) != 0)
						return 1;
				}else if(!hasplain(v.o, holekey(i)) &&
				   (i < v.o.nelem || hasplain(v.o, elemkey(i))))
					return 1;
			}else if(hasplain(v.o, name) &&
			   !(len name >= 2 && name[0:2] == "@@" &&
			     !(len name >= 6 && name[0:6] == "@@sym:")))
				return 1;
			if(arrproto != nil &&
			   hasprop(mkobj(arrproto), name, depth + 1))
				return 1;
		}else if(hasplain(v.o, name))
			return 1;
		if(v.o.nkind == OK_ITER || v.o.nkind == OK_MAP ||
		   v.o.nkind == OK_SET || v.o.nkind == OK_PROMISE ||
		   v.o.nkind == OK_REGEX || v.o.nkind == OK_DVIEW ||
		   v.o.nkind == OK_ABUF || v.o.nkind == OK_SYMBOL ||
		   v.o.nkind == OK_GEN || v.o.nkind == OK_DATE ||
		   v.o.nkind == OK_RESP || v.o.nkind == OK_ASYNC ||
		   v.o.nkind == OK_BOX)
			if(getprop(v, name).tag != JsRead->VUNDEF)
				return 1;
		if(v.o.proto != nil && hasprop(mkobj(v.o.proto), name, depth + 1))
			return 1;
		if(objproto != nil && v.o.proto != objproto && hasplain(objproto, name))
			return 1;
	}
	return 0;
}

# array-method index presence: typed arrays always visit their captured
# length (elements read as undefined once the buffer is detached)
tapresent(v: JsRead->V, name: string): int
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_LIST &&
	   v.o.takind != 0){
		i := arrayname(name);
		if(i < 0)
			return hasplain(v.o, name);
		return i < v.o.nelem;
	}
	return hasprop(v, name, 0);
}

ownkeysv(v: JsRead->V): ref JsRead->Obj
{
	if(v.tag == JsRead->VOBJ)
		return objkeysall(v.o);
	k := newlist();
	if(v.tag == JsRead->VFUNC){
		listpush(k, mkstr("length"));
		listpush(k, mkstr("name"));
		if(!isgoney(v.f, "prototype"))
			listpush(k, mkstr("prototype"));
		for(i := 0; i < v.f.nprop; i++)
			if(!(len v.f.props[i].name >= 2 &&
			     v.f.props[i].name[0:2] == "@@"))
				listpush(k, mkstr(v.f.props[i].name));
	}else if(v.tag == VNATIVE){
		if(nativeprops != nil && v.b >= 0 &&
		   v.b < len nativeprops && nativeprops[v.b] != nil)
			for(i := 0; i < nativeprops[v.b].nprop; i++)
				listpush(k, mkstr(
					nativeprops[v.b].props[i].name));
	}
	return k;
}

# ValidateTypedArray: detached or shrunk buffers make methods throw
tavalidate(v: JsRead->V)
{
	if(v.tag != JsRead->VOBJ || v.o.nkind != OK_LIST ||
	   v.o.takind == 0)
		return;
	o := v.o;
	tasync(o);
	if(o.pval.tag == JsRead->VOBJ && o.pval.o.nkind == OK_ABUF){
		if(o.pval.o.tstr == "detached")
			typethrow("ArrayBuffer is detached");
		if(o.off + o.nelem * tabytes(o.takind) > o.pval.o.off)
			typethrow("typed array is out of bounds");
	}
}

# %TypedArray%.prototype methods: a callable that first checks the receiver
tafn(v: JsRead->V, name: string): JsRead->V
{
	if(v.tag != VNATIVE)
		return v;
	bo := ref JsRead->Obj;
	bo.nkind = OK_BOUND;
	bo.tstr = "taguard";
	bo.off = v.b;
	bo.boxed = name;
	bo.nelem = arityof(name);
	if(v.b >= 0 && v.b < len natlen && natlen[v.b] >= 0)
		bo.nelem = natlen[v.b];
	return mkobj(bo);
}

# ArraySpeciesCreate validation for methods that build a new array
needcb(argv: array of JsRead->V)
{
	c := mkundef();
	if(argv != nil && len argv >= 1)
		c = argv[0];
	if(c.tag != JsRead->VFUNC && c.tag != VNATIVE &&
	   !(c.tag == JsRead->VOBJ && (c.o.nkind == OK_BOUND ||
	     c.o.nkind == OK_PROXY)))
		typethrow("callback is not a function");
}

arrspeciescheck(origv: JsRead->V)
{
	if(origv.tag != JsRead->VOBJ && origv.tag != JsRead->VFUNC)
		return;
	cv := getprop(origv, "constructor");
	sp := cv;
	if(cv.tag == JsRead->VOBJ || cv.tag == JsRead->VFUNC ||
	   cv.tag == VNATIVE){
		sp = getprop(cv, "@@species");
		if(sp.tag == JsRead->VNULL)
			sp = mkundef();
	}
	if(sp.tag == JsRead->VUNDEF)
		return;
	if(sp.tag != JsRead->VFUNC && sp.tag != VNATIVE &&
	   !(sp.tag == JsRead->VOBJ && sp.o.nkind == OK_BOUND))
		typethrow("species is not a constructor");
}

# construct the result object for an array method via @@species
# define an element for a species-constructed array; TypeError when the
# target is not extensible or the property is read-only
cset(tgt: JsRead->V, k: int, val: JsRead->V)
{
	if(tgt.tag == JsRead->VOBJ){
		to2 := tgt.o;
		nm2 := sys->sprint("%d", k);
		ex := hasplain(to2, nm2);
		if(to2.nkind == OK_LIST && k >= 0 && k < to2.nelem)
			ex = 1;
		if(!ex && to2.frozen != 0)
			typethrow("object is not extensible");
		if(ex && hasplain(to2, nm2) &&
		   (pfget(to2, nm2) & P_NONWRITE) != 0)
			typethrow("property is not writable");
		ek2 := elemkey(k);
		if(hasplain(to2, ek2) &&
		   (pfget(to2, ek2) & P_NONWRITE) != 0)
			typethrow("property is not writable");
		pv2 := getplain(to2, nm2);
		if(pv2.tag == JsRead->VOBJ &&
		   pv2.o.nkind == OK_ACCESSOR)
			typethrow("property cannot be redefined");
	}
	setindex(tgt, mkint(k), val);
}

# @@isConcatSpreadable / IsArray for concat
concatspread(v: JsRead->V): int
{
	if(v.tag == JsRead->VOBJ || v.tag == JsRead->VFUNC){
		isc := getprop(v, "@@isConcatSpreadable");
		if(isc.tag != JsRead->VUNDEF)
			return truthy(isc);
	}
	if(v.tag == JsRead->VOBJ){
		if(v.o.nkind == OK_LIST)
			return v.o.takind == 0 &&
				v.o.tstr != "@@args";
		if(v.o.nkind == OK_PROXY){
			tv := v.o.pval;
			if(tv.tag == JsRead->VOBJ &&
			   tv.o.nkind == OK_LIST &&
			   tv.o.takind == 0)
				return 1;
		}
	}
	return 0;
}

# CreateDataPropertyOrThrow (used when array algorithms build result elements)
cdefine(tgt: JsRead->V, k: int, val: JsRead->V)
{
	if(tgt.tag == JsRead->VOBJ && tgt.o.nkind == OK_LIST &&
	   tgt.o.takind != 0){
		if(k < 0 || k >= tgt.o.nelem || tasetok(tgt.o, k) == 0)
			typethrow("Invalid typed array index");
		setindex(tgt, mkint(k), val);
		return;
	}
	if(tgt.tag == JsRead->VOBJ &&
	   (tgt.o.nkind == OK_PLAIN || tgt.o.nkind == OK_LIST)){
		d := ref JsRead->Obj;
		d.nkind = OK_PLAIN;
		setplain(d, "value", val);
		setplain(d, "writable", mkbool(1));
		setplain(d, "enumerable", mkbool(1));
		setplain(d, "configurable", mkbool(1));
		defpropobj(tgt.o, sys->sprint("%d", k), d);
		return;
	}
	setindex(tgt, mkint(k), val);
}

arrspeciescreate(recv: JsRead->V, n: int): JsRead->V
{
	# ArraySpeciesCreate is only consulted when the receiver IsArray
	isarr := 0;
	if(recv.tag == JsRead->VOBJ){
		if(recv.o.nkind == OK_LIST)
			isarr = 1;
		else if(recv.o.nkind == OK_PROXY){
			tv := recv.o.pval;
			if(tv.tag == JsRead->VOBJ && tv.o.nkind == OK_LIST)
				isarr = 1;
		}
	}
	if(!isarr)
		return mkobj(newlist());
	sp := mkundef();
	cv := getprop(recv, "constructor");
	if(cv.tag == JsRead->VOBJ || cv.tag == JsRead->VFUNC ||
	   cv.tag == VNATIVE){
		sp = getprop(cv, "@@species");
		if(sp.tag == JsRead->VNULL)
			sp = mkundef();
	}else
		sp = cv;
	if(sp.tag == JsRead->VUNDEF ||
	   (sp.tag == VNATIVE && sp.b == N_ARRAY_CTOR))
		return mkobj(newlist());
	if(sp.tag != JsRead->VFUNC && sp.tag != VNATIVE &&
	   !(sp.tag == JsRead->VOBJ && sp.o.nkind == OK_BOUND))
		typethrow("species is not a constructor");
	res := constructv(curg, currr, sp, mkundef(),
		array[1] of {* => mkint(n)});
	if(res.tag != JsRead->VOBJ && res.tag != JsRead->VFUNC)
		typethrow("species constructor returned a primitive");
	return res;
}

# true for the native ids shared by Array and %TypedArray% prototype methods
isamethodid(id: int): int
{
	if(id >= N_ARR_PUSH && id <= N_ARR_INCLUDES)
		return 1;
	if(id >= N_ARR_EVERY && id <= N_ARR_VALUES)
		return 1;
	if(id >= N_ARR_FINDLAST && id <= N_ARR_TOSTRING)
		return 1;
	if(id == N_ARR_ITER || id == N_TA_SET || id == N_TA_SUBARRAY ||
	   id == N_TA_SLICE)
		return 1;
	return 0;
}

tabytes(k: int): int
{
	if(k == TA_INT8 || k == TA_UINT8 || k == TA_UINT8C)
		return 1;
	if(k == TA_INT16 || k == TA_UINT16)
		return 2;
	if(k == TA_INT32 || k == TA_UINT32 || k == TA_FLOAT32)
		return 4;
	return 8;
}

tabig(k: int): int
{
	return k == TA_BIGINT64 || k == TA_BIGUINT64;
}

taname(k: int): string
{
	if(k == TA_INT8) return "Int8Array";
	if(k == TA_UINT8) return "Uint8Array";
	if(k == TA_UINT8C) return "Uint8ClampedArray";
	if(k == TA_INT16) return "Int16Array";
	if(k == TA_UINT16) return "Uint16Array";
	if(k == TA_INT32) return "Int32Array";
	if(k == TA_UINT32) return "Uint32Array";
	if(k == TA_FLOAT32) return "Float32Array";
	if(k == TA_FLOAT64) return "Float64Array";
	if(k == TA_BIGINT64) return "BigInt64Array";
	if(k == TA_BIGUINT64) return "BigUint64Array";
	return "Array";
}

tacoerce(k: int, v: JsRead->V): JsRead->V
{
	if(k == TA_BIGINT64 || k == TA_BIGUINT64){
		pv := toprim(curg, currr, v, "number");
		if(pv.tag == JsRead->VINT || pv.tag == JsRead->VREAL)
			typethrow("Cannot convert a number to a BigInt");
		return mkbig(tobig(pv));
	}
	x := numval(toprim(curg, currr, v, "number"));
	if(k == TA_FLOAT64)
		return mkreal(x);
	if(k == TA_FLOAT32)
		return mkreal(bits32(enc32(x) & big 16rFFFFFFFF));
	if(isnanx(x) || isinfx(x))
		return mkint(0);
	if(k == TA_UINT8C){
		if(x <= 0.0)
			return mkint(0);
		if(x >= 255.0)
			return mkint(255);
		n0 := int x;
		if(real n0 > x)
			n0--;
		if(x - real n0 >= 0.5)
			n0++;
		return mkint(n0);
	}
	if(x > 2147483647.0 || x < -2147483647.0){
		bx := real2big(x) & big 16rFFFFFFFF;
		x = real (int bx);
	}
	n := truncr(x);
	if(k == TA_INT8){
		n = n & 16rFF;
		if(n >= 128)
			n -= 256;
	}else if(k == TA_UINT8)
		n = n & 16rFF;
	else if(k == TA_INT16){
		n = n & 16rFFFF;
		if(n >= 32768)
			n -= 65536;
	}else if(k == TA_UINT16)
		n = n & 16rFFFF;
	else if(k == TA_UINT32 || k == TA_INT32){
		u := (big n) & big 16rFFFFFFFF;
		if(k == TA_INT32 && u >= big 16r80000000)
			u -= big 16r100000000;
		if(k == TA_UINT32 && u >= big 2147483648)
			return mkreal(real u);
		n = int u;
	}
	return mkint(n);
}

newtyped(k: int, n: int): ref JsRead->Obj
{
	o := newlist();
	o.takind = k;
	if(len taprotos == 11 && taprotos[k - TA_INT8] != nil)
		o.proto = taprotos[k - TA_INT8];
	o.elems = array[n] of JsRead->V;
	for(i := 0; i < n; i++){
		if(k == TA_BIGINT64 || k == TA_BIGUINT64)
			o.elems[i] = mkbig(big 0);
		else
			o.elems[i] = tacoerce(k, mkint(0));
	}
	o.nelem = n;
	return o;
}

filltyped(k: int, src: ref JsRead->Obj): ref JsRead->Obj
{
	o := newtyped(k, src.nelem);
	for(i := 0; i < src.nelem; i++)
		o.elems[i] = tacoerce(k, src.elems[i]);
	return o;
}

newlist(): ref JsRead->Obj
{
	o := ref JsRead->Obj;
	o.nkind = OK_LIST;
	o.elems = array[8] of JsRead->V;
	return o;
}

# flatten a list into out, up to depth
flatten(o: ref JsRead->Obj, depth: int, out: ref JsRead->Obj, lim: int)
{
	for(i := 0; i < o.nelem && out.nelem < lim; i++){
		v := o.elems[i];
		if(depth > 0 && v.tag == JsRead->VOBJ && v.o.nkind == OK_LIST)
			flatten(v.o, depth - 1, out, lim);
		else
			listpush(out, v);
	}
}

# module namespace [[OwnPropertyKeys]]: exported names sorted, then symbols
nskeys(o: ref JsRead->Obj, all: int): ref JsRead->Obj
{
	n := 0;
	for(i := 0; i < o.nprop; i++){
		nm := o.props[i].name;
		if(!(len nm >= 2 && nm[0:2] == "@@"))
			n++;
	}
	a := array[n] of string;
	n = 0;
	for(i = 0; i < o.nprop; i++){
		nm := o.props[i].name;
		if(!(len nm >= 2 && nm[0:2] == "@@")){
			a[n] = nm;
			n++;
		}
	}
	for(i = 1; i < n; i++){
		v := a[i];
		j := i - 1;
		while(j >= 0 && strcmp2(a[j], v) > 0){
			a[j + 1] = a[j];
			j--;
		}
		a[j + 1] = v;
	}
	k := newlist();
	for(i = 0; i < n; i++)
		listpush(k, mkstr(a[i]));
	if(all != 0)
		for(i = 0; i < o.nprop; i++){
			nm := o.props[i].name;
			if(len nm >= 2 && nm[0:2] == "@@")
				listpush(k, mkstr(nm));
		}
	return k;
}

objkeys(o: ref JsRead->Obj): ref JsRead->Obj
{
	i: int;
	if(o.isns != 0)
		return nskeys(o, 0);
	if(o.nkind == OK_PROXY){
		pv := mkobj(o);
		all := objkeysall(o);
		res := newlist();
		for(ki2 := 0; ki2 < all.nelem; ki2++){
			kn2 := strval(all.elems[ki2]);
			dsc2 := proxy_desc(pv, kn2);
			if(dsc2.tag == JsRead->VOBJ &&
			   truthy(getprop(dsc2, "enumerable")))
				listpush(res, mkstr(kn2));
		}
		return res;
	}
	k := newlist();
	if(o.nkind == OK_BOUND){
		if(!hasplain(o, "@@gone_length"))
			listpush(k, mkstr("length"));
		if(!hasplain(o, "@@gone_name"))
			listpush(k, mkstr("name"));
		for(i = 0; i < o.nprop; i++){
			nm := o.props[i].name;
			if(len nm >= 2 && nm[0:2] == "@@")
				continue;
			listpush(k, mkstr(nm));
		}
		return k;
	}
	if(o.nkind == OK_LIST){
		for(i = 0; i < o.nelem; i++){
			if(hasplain(o, holekey(i)))
				continue;
			ek := elemkey(i);
			if(hasplain(o, ek) && (pfget(o, ek) & P_NONENUM) != 0)
				continue;
			listpush(k, mkstr(sys->sprint("%d", i)));
		}
		for(i = 0; i < o.nprop; i++){
			nm := o.props[i].name;
			if(len nm >= 2 && nm[0:2] == "@@")
				continue;
			if((o.props[i].flags & 1) == 0)
				listpush(k, mkstr(nm));
		}
	}else{
		for(i = 0; i < o.nprop; i++)
			if((o.props[i].flags & 1) == 0 &&
			   !(len o.props[i].name >= 2 &&
			     o.props[i].name[0:2] == "@@"))
				listpush(k, mkstr(o.props[i].name));
	}
	return k;
}

objkeysall(o: ref JsRead->Obj): ref JsRead->Obj
{
	i: int;
	if(o.isns != 0)
		return nskeys(o, 1);
	if(o.nkind == OK_PROXY){
		pv := mkobj(o);
		tr := proxytrap(pv, "ownKeys");
		if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
			one := array[1] of JsRead->V;
			one[0] = o.pval;
			rv := callv(curg, currr, tr, o.gfn, one);
			if(rv.tag != JsRead->VOBJ &&
			   rv.tag != JsRead->VFUNC)
				typethrow("ownKeys result is not an object");
			ks := materialize(rv);
			for(kq := 0; kq < ks.nelem; kq++){
				kv := ks.elems[kq];
				if(kv.tag != JsRead->VSTR &&
				   !(kv.tag == JsRead->VOBJ &&
				     kv.o.nkind == OK_SYMBOL))
					typethrow("ownKeys element is not a property key");
			}
			for(ki := 0; ki < ks.nelem; ki++)
				for(kj := ki + 1; kj < ks.nelem; kj++)
					if(sameval(ks.elems[ki],
					   ks.elems[kj]))
						typethrow("ownKeys duplicate");
			tv := o.pval;
			if(tv.tag == JsRead->VOBJ){
				tk := objkeysall(tv.o);
				for(ti := 0; ti < tk.nelem; ti++){
					tn := strval(tk.elems[ti]);
					found := 0;
					for(ki = 0; ki < ks.nelem; ki++)
						if(propekey(ks.elems[ki]) == tn)
							found = 1;
					if(!found && ((inv_flags(tv, tn) &
					    P_NONCONF) != 0 || inv_frozen(tv)))
						typethrow("ownKeys invariant");
				}
				if(inv_frozen(tv)){
					for(ki = 0; ki < ks.nelem; ki++){
						kn2 := strval(ks.elems[ki]);
						f2 := 0;
						for(ti := 0; ti < tk.nelem; ti++)
							if(strval(tk.elems[ti]) == kn2)
								f2 = 1;
						if(!f2)
							typethrow("ownKeys invariant");
					}
				}
			}
			return ks;
		}
		return objkeysall(o.pval.o);
	}
	k := newlist();
	if(o.nkind == OK_BOUND){
		if(!hasplain(o, "@@gone_length"))
			listpush(k, mkstr("length"));
		if(!hasplain(o, "@@gone_name"))
			listpush(k, mkstr("name"));
		for(i = 0; i < o.nprop; i++){
			nm := o.props[i].name;
			if(len nm >= 2 && nm[0:2] == "@@")
				continue;
			listpush(k, mkstr(nm));
		}
		return k;
	}
	if(o.nkind == OK_LIST){
		for(i = 0; i < o.nelem; i++){
			if(hasplain(o, holekey(i)))
				continue;
			if(o.takind != 0 && tasetok(o, i) == 0)
				continue;
			listpush(k, mkstr(sys->sprint("%d", i)));
		}
		if(o.takind == 0 &&
		   !(o.tstr == "@@args" && hasplain(o, "@@gone_length")))
			listpush(k, mkstr("length"));
		for(i = 0; i < o.nprop; i++){
			nm := o.props[i].name;
			if(len nm >= 2 && nm[0:2] == "@@" &&
			   !(len nm >= 6 && nm[0:6] == "@@sym:"))
				continue;
			listpush(k, mkstr(nm));
		}
	}else{
		for(i = 0; i < o.nprop; i++){
			nm := o.props[i].name;
			if(len nm >= 2 && nm[0:2] == "@@" &&
			   !(len nm >= 6 && nm[0:6] == "@@sym:"))
				continue;
			listpush(k, mkstr(nm));
		}
	}
	return k;
}

bindfn(target: JsRead->V, thisv: JsRead->V): JsRead->V
{
	bo := ref JsRead->Obj;
	bo.nkind = OK_BOUND;
	bo.pval = target;
	bo.gfn = thisv;
	return mkobj(bo);
}

mkmodeiter(src: JsRead->V, keys: ref JsRead->Obj, mode: int): JsRead->V
{
	io := ref JsRead->Obj;
	io.nkind = OK_ITER;
	io.pval = src;
	io.etype = mode;
	io.elems = keys.elems;
	io.nelem = keys.nelem;
	io.off = 0;
	return mkobj(io);
}

# Get(O, k) for a typed array: undefined when detached or past the buffer
taelem(o: ref JsRead->Obj, i: int): JsRead->V
{
	if(o.takind == 0)
		return o.elems[i];
	if(o.pval.tag == JsRead->VOBJ && o.pval.o.nkind == OK_ABUF &&
	   o.pval.o.tstr == "detached")
		return mkundef();
	if(o.pval.tag == JsRead->VOBJ && o.pval.o.nkind == OK_ABUF &&
	   len o.pval.o.elems > 0){
		bd := o.pval.o;
		nb := tabytes(o.takind);
		if(o.off + (i + 1) * nb > bd.off ||
		   o.off + i * nb >= len bd.elems)
			return mkundef();
		return tadec1(bd, o.off + i * nb, o.takind);
	}
	return o.elems[i];
}

# Set(O, k, v) is ignored when detached or past the buffer
tasetok(o: ref JsRead->Obj, i: int): int
{
	if(o.takind == 0)
		return 1;
	if(o.pval.tag == JsRead->VOBJ && o.pval.o.nkind == OK_ABUF &&
	   o.pval.o.tstr == "detached")
		return 0;
	if(o.pval.tag == JsRead->VOBJ && o.pval.o.nkind == OK_ABUF &&
	   len o.pval.o.elems > 0){
		bd := o.pval.o;
		if(o.off + (i + 1) * tabytes(o.takind) > bd.off)
			return 0;
	}
	return 1;
}

joinarray(o: ref JsRead->Obj, sep: string): string
{
	out := "";
	for(i := 0; i < o.nelem; i++){
		if(i > 0)
			out += sep;
		ev := o.elems[i];
		if(o.takind != 0)
			ev = taelem(o, i);
		if(hasplain(o, holekey(i)) || ev.tag == JsRead->VUNDEF)
			continue;
		out += strval(ev);
	}
	return out;
}

# ToPrimitive: objects convert through valueOf, then toString
toprim(g: ref G, rr: ref JsRead->R, v: JsRead->V, hint: string): JsRead->V
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_BOX)
		return v.o.pval;
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL)
		typethrow("cannot convert a Symbol to a primitive value");
	if(v.tag != JsRead->VOBJ && v.tag != JsRead->VFUNC)
		return v;
	if(v.tag == JsRead->VOBJ){
		tp := getprop(v, "@@toPrimitive");
		if(tp.tag == JsRead->VFUNC || tp.tag == VNATIVE){
			r := callv(g, rr, tp, v, array[1] of {* => mkstr(hint)});
			if(r.tag == JsRead->VOBJ || r.tag == JsRead->VFUNC)
				typethrow("@@toPrimitive must return a primitive value");
			return r;
		}
	}
	if(v.tag == JsRead->VFUNC){
		fv := getprop(v, "valueOf");
		if(fv.tag == JsRead->VFUNC || fv.tag == VNATIVE){
			r := callv(g, rr, fv, v, nil);
			if(r.tag != JsRead->VOBJ && r.tag != JsRead->VFUNC)
				return r;
		}
		tv := getprop(v, "toString");
		if(tv.tag == JsRead->VFUNC || tv.tag == VNATIVE){
			r := callv(g, rr, tv, v, nil);
			if(r.tag != JsRead->VOBJ && r.tag != JsRead->VFUNC)
				return r;
		}
		return mkstr(strval(v));
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_DATE){
		if(hint != "number")
			return mkstr(datefmt(v.o));
		return mkreal(v.o.dval);
	}
	if(hint == "string"){
		tv0 := getprop(v, "toString");
		if(tv0.tag == JsRead->VFUNC || tv0.tag == VNATIVE){
			r := callv(g, rr, tv0, v, nil);
			if(r.tag != JsRead->VOBJ && r.tag != JsRead->VFUNC)
				return r;
		}
	}
	fv := getprop(v, "valueOf");
	if(fv.tag == JsRead->VFUNC || fv.tag == VNATIVE){
		r := callv(g, rr, fv, v, nil);
		if(r.tag != JsRead->VOBJ && r.tag != JsRead->VFUNC)
			return r;
	}
	tv := getprop(v, "toString");
	if(tv.tag == JsRead->VFUNC || tv.tag == VNATIVE){
		r := callv(g, rr, tv, v, nil);
		if(r.tag != JsRead->VOBJ && r.tag != JsRead->VFUNC)
			return r;
	}
	typethrow("cannot convert object to primitive value");
	return mkundef();
}

arith(g: ref G, rr: ref JsRead->R, k: int, a: JsRead->V, b: JsRead->V): JsRead->V
{
	v: JsRead->V;
	hint := "number";
	if(k == K_ADD)
		hint = "default";
	if(a.tag == JsRead->VOBJ || a.tag == JsRead->VFUNC)
		a = toprim(g, rr, a, hint);
	if(b.tag == JsRead->VOBJ || b.tag == JsRead->VFUNC)
		b = toprim(g, rr, b, hint);
	if(k == K_ADD && (a.tag == JsRead->VSTR || b.tag == JsRead->VSTR)){
		v.tag = JsRead->VSTR;
		v.s = strval(a) + strval(b);
		return v;
	}
	if(a.tag == JsRead->VBIG || b.tag == JsRead->VBIG){
		if((a.tag == JsRead->VBIG) != (b.tag == JsRead->VBIG))
			typethrow("Cannot mix BigInt and other types");
		aw := a.tag == JsRead->VBIG && a.g != nil && a.g.w != 0;
		bw := b.tag == JsRead->VBIG && b.g != nil && b.g.w != 0;
		if((aw || bw) && (k == K_ADD || k == K_SUB)){
			ag := a.g;
			bg := b.g;
			if(!aw)
				ag = wbfrombig(a.bigv);
			if(!bw)
				bg = wbfrombig(b.bigv);
			sg := 0;
			if(k == K_SUB)
				sg = 1;
			v.tag = JsRead->VBIG;
			v.g = wbadd(ag, bg, sg);
			return v;
		}
		x := tobig(a);
		y := tobig(b);
		if(k == K_ADD)
			return mkbig(x + y);
		if(k == K_SUB)
			return mkbig(x - y);
		if(k == K_MUL)
			return mkbig(x * y);
		if(k == K_DIV){
			if(y == big 0)
				errthrow(E_RANGE, "Division by zero");
			return mkbig(x / y);
		}
		if(k == K_MOD){
			if(y == big 0)
				errthrow(E_RANGE, "Division by zero");
			return mkbig(x % y);
		}
	}
	if(a.tag == JsRead->VINT && b.tag == JsRead->VINT && k != K_DIV){
		rr9 := big 0;
		if(k == K_ADD)
			rr9 = big a.b + big b.b;
		else if(k == K_SUB)
			rr9 = big a.b - big b.b;
		else
			rr9 = big a.b * big b.b;
		if(rr9 >= big -2147483648 && rr9 <= big 2147483647)
			return mkint(int rr9);
		v.tag = JsRead->VREAL;
		v.r = real rr9;
		return v;
	}
	x := numval(a);
	y := numval(b);
	if(isnanx(x) || isnanx(y)){
		v.tag = JsRead->VREAL;
		v.r = nanval();
		return v;
	}
	if(isinfx(x) || isinfx(y)){
		bad := 0;
		if(k == K_ADD && isinfx(x) && isinfx(y) && (x > 0.0) != (y > 0.0))
			bad = 1;
		if(k == K_SUB && isinfx(x) && isinfx(y) && (x > 0.0) == (y > 0.0))
			bad = 1;
		if(bad){
			v.tag = JsRead->VREAL;
			v.r = nanval();
			return v;
		}
	}
	v.tag = JsRead->VREAL;
	case k {
	K_ADD => v.r = x + y;
	K_SUB => v.r = x - y;
	K_MUL => v.r = x * y;
	K_DIV => v.r = x / y;
	* => vmabort("js: op");
	}
	return v;
}

strval(v: JsRead->V): string
{
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_BOX)
		return strval(v.o.pval);
	if(v.tag == JsRead->VSTR)
		return v.s;
	if(v.tag == JsRead->VINT)
		return sys->sprint("%d", v.b);
	if(v.tag == JsRead->VREAL){
		if(isnanx(v.r))
			return "NaN";
		if(v.r >= 1.0e-6 && v.r < 1.0e21)
			return fmtdec(v.r);
		if(v.r <= -1.0e-6 && v.r > -1.0e21)
			return fmtdec(v.r);
		if(v.r > infval())
			return "Infinity";
		if(v.r < -infval())
			return "-Infinity";
		if(v.r == 0.0)
			return "0";
		if(v.r > -1.0e21 && v.r < 1.0e21){
			if(v.r >= 2147483648.0 || v.r <= -2147483648.0)
				return sys->sprint("%.0f", v.r);
			n := int v.r;
			if(real n == v.r)
				return sys->sprint("%.0f", v.r);
		}
		if(v.r > -1.0e-6 && v.r < 1.0e-6)
			return sys->sprint("%g", v.r);
		n := int v.r;
		if(real n == v.r && v.r > -2147483648.0 && v.r < 2147483648.0)
			return sys->sprint("%d", n);
		return sys->sprint("%g", v.r);
	}
	if(v.tag == JsRead->VBIG){
		if(v.g != nil && v.g.w != 0)
			return wbstr(v.g);
		return sys->sprint("%bd", v.bigv);
	}
	if(v.tag == JsRead->VBOOL){
		if(v.b)
			return "true";
		return "false";
	}
	if(v.tag == JsRead->VNULL)
		return "null";
	if(v.tag == JsRead->VOBJ && v.o.etype != 0){
		nm := errname(v.o.etype);
		msg := strval(getplain(v.o, "message"));
		if(msg == "")
			return nm;
		return nm + ": " + msg;
	}
	if(v.tag == JsRead->VFUNC)
		return "function () { [native code] }";
	if(v.tag == VNATIVE)
		return "function () { [native code] }";
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_BOUND)
		return "function () { [native code] }";
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_PROXY){
		pv := v.o.pval;
		if(pv.tag == JsRead->VFUNC || pv.tag == VNATIVE ||
		   (pv.tag == JsRead->VOBJ && pv.o.nkind == OK_BOUND))
			return "function () { [native code] }";
	}
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_LIST)
		return joinarray(v.o, ",");
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_DATE)
		return datefmt(v.o);
	if(v.tag == JsRead->VOBJ && v.o.nkind == OK_SYMBOL){
		(sd2, sh2) := symdesc(v.o);
		if(!sh2)
			return "Symbol()";
		return "Symbol(" + sd2 + ")";
	}
	if(v.tag == JsRead->VOBJ)
		return "[object Object]";
	return "undefined";
}

locget(fr: ref Frame, i: int): JsRead->V
{
	if(i < 0 || i >= len fr.loc)
		return mkundef();
	if(fr.cells != nil && i < len fr.cells && fr.cells[i] != nil)
		return fr.cells[i].pval;
	return fr.loc[i];
}

locset(fr: ref Frame, i: int, v: JsRead->V)
{
	if(i < 0 || i >= len fr.loc)
		return;
	if(fr.cells != nil && i < len fr.cells && fr.cells[i] != nil)
		fr.cells[i].pval = v;
	else
		fr.loc[i] = v;
}

argget(fr: ref Frame, i: int): JsRead->V
{
	if(i < 0 || i >= len fr.args)
		return mkundef();
	if(fr.argcells[i] != nil)
		return fr.argcells[i].pval;
	return fr.args[i];
}

argset(fr: ref Frame, i: int, v: JsRead->V)
{
	if(i < 0 || i >= len fr.args)
		return;
	if(fr.argcells[i] != nil)
		fr.argcells[i].pval = v;
	else
		fr.args[i] = v;
}

vrefget(fr: ref Frame, i: int): JsRead->V
{
	if(fr.env == nil || i < 0 || i >= len fr.env || fr.env[i] == nil)
		return mkundef();
	return fr.env[i].pval;
}

vrefset(fr: ref Frame, i: int, v: JsRead->V)
{
	if(fr.env == nil || i < 0 || i >= len fr.env || fr.env[i] == nil)
		return;
	fr.env[i].pval = v;
}

argat(argv: array of JsRead->V, i: int): JsRead->V
{
	if(argv == nil || i < 0 || i >= len argv)
		return mkundef();
	return argv[i];
}

mkresult(v: JsRead->V, done: int): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_PLAIN;
	setplain(o, "value", v);
	setplain(o, "done", mkbool(done));
	return mkobj(o);
}

# func_kind lives in the middle of the 16-bit flags field: bit 4 is
# generator, bit 5 async. Checking bytecode[0] misses generators whose
# prologue (arguments, home object) comes before initial_yield.
isgen(f: ref JsRead->Func): int
{
	return (f.flags & (1 << 4)) != 0;
}

isasync(f: ref JsRead->Func): int
{
	return (f.flags & (1 << 5)) != 0;
}

mkframe(f: ref JsRead->Func, args: array of JsRead->V, recv: JsRead->V,
        env: array of ref JsRead->Obj): ref Frame
{
	fr := ref Frame;
	fr.f = f;
	fr.rr = f.rr;
	fr.newt = newtargetv;
	newtargetv = mkundef();
	fr.thisv = recv;
	fr.env = env;
	fr.pc = 0;
	fr.sp = 0;
	fr.stk = array[f.nstack + 16] of JsRead->V;
	fr.loc = array[len f.locals] of JsRead->V;
	fr.cells = array[len f.locals] of ref JsRead->Obj;
	fr.catchsp = array[32] of int;
	fr.catchpc = array[32] of int;
	for(i := 0; i < len fr.loc; i++)
		fr.loc[i].tag = JsRead->VUNDEF;
	na := f.nargs;
	if(args != nil && len args > na)
		na = len args;
	fr.args = array[na] of JsRead->V;
	fr.argcells = array[na] of ref JsRead->Obj;
	for(i = 0; i < na; i++){
		fr.args[i].tag = JsRead->VUNDEF;
		if(args != nil && i < len args)
			fr.args[i] = args[i];
	}
	return fr;
}

# description and presence for a symbol object
symdesc(o: ref JsRead->Obj): (string, int)
{
	b := o.boxed;
	if(len b >= 8 && b[0:8] == "@@sym:f:")
		return (b[8:], 1);
	if(len b >= 8 && b[0:8] == "@@sym:u:"){
		k := 8;
		while(k < len b && b[k] != ':')
			k++;
		if(k < len b)
			return (b[k+1:], 1);
		return ("", 0);
	}
	return (b, 1);
}

pvkey(sym: JsRead->V): string
{
	if(sym.tag == JsRead->VOBJ && sym.o.nkind == OK_SYMBOL)
		return sym.o.boxed;
	return "";
}

hasplain(o: ref JsRead->Obj, name: string): int
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name)
			return 1;
	return 0;
}

sameobj(a: JsRead->V, b: JsRead->V): int
{
	if(a.tag == JsRead->VOBJ && b.tag == JsRead->VOBJ)
		return a.o == b.o;
	if(a.tag == JsRead->VFUNC && b.tag == JsRead->VFUNC)
		return a.f == b.f;
	if(a.tag == VNATIVE && b.tag == VNATIVE)
		return a.b == b.b;
	return 0;
}

fpfget(o: ref JsRead->Func, name: string): int
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name)
			return o.props[i].flags;
	return 0;
}

hasfprop(o: ref JsRead->Func, name: string): int
{
	for(i := 0; i < o.nprop; i++)
		if(o.props[i].name == name)
			return 1;
	return 0;
}

getpriv(obj: JsRead->V, sym: JsRead->V): JsRead->V
{
	k := pvkey(sym);
	if(k != ""){
		if(obj.tag == JsRead->VOBJ && hasplain(obj.o, k))
			return getplain(obj.o, k);
		if(obj.tag == JsRead->VFUNC && hasfprop(obj.f, k))
			return getfprop(obj.f, k);
	}
	typethrow("cannot read private member from an object whose class did not declare it");
	return mkundef();
}

brandkey(home: JsRead->V): string
{
	if(home.tag == JsRead->VOBJ){
		bk := getplain(home.o, "@@brandkey");
		if(bk.tag == JsRead->VSTR)
			return bk.s;
	}else if(home.tag == JsRead->VFUNC)
		if(hasfprop(home.f, "@@brandkey"))
			return strval(getfprop(home.f, "@@brandkey"));
	return "";
}

addbrand(obj: JsRead->V, home: JsRead->V)
{
	k := brandkey(home);
	if(k == ""){
		if(home.tag != JsRead->VOBJ && home.tag != JsRead->VFUNC)
			typethrow("invalid brand operand");
		privcount++;
		k = "#brand:" + sys->sprint("%d", privcount);
		if(home.tag == JsRead->VOBJ)
			setplain(home.o, "@@brandkey", mkstr(k));
		else
			setfprop(home.f, "@@brandkey", mkstr(k));
	}
	if(obj.tag == JsRead->VNULL || obj.tag == JsRead->VUNDEF)
		return;
	if(obj.tag == JsRead->VOBJ){
		setplain(obj.o, k, mkbool(1));
		markhidden(obj.o, k);
	}else if(obj.tag == JsRead->VFUNC){
		setfprop(obj.f, k, mkbool(1));
		markhiddenf(obj.f, k);
	}else
		typethrow("invalid brand operand");
}

hasbrand(obj: JsRead->V, func: JsRead->V): int
{
	home: JsRead->V;
	if(func.tag == JsRead->VFUNC)
		home = getfprop(func.f, "@@home");
	else
		home = func;
	k := brandkey(home);
	if(k == "")
		return 0;
	if(obj.tag == JsRead->VOBJ)
		return hasplain(obj.o, k);
	if(obj.tag == JsRead->VFUNC)
		return hasfprop(obj.f, k);
	return 0;
}

scopable(obj: JsRead->V, name: string): int
{
	uv := getprop(obj, "Symbol.unscopables");
	if(uv.tag == JsRead->VOBJ){
		if(uv.o.nkind == OK_LIST){
			for(i := 0; i < uv.o.nelem; i++)
				if(strval(uv.o.elems[i]) == name)
					return 0;
			return 1;
		}
		if(hasprop(uv, name, 0))
			return 0;
	}
	return 1;
}

arglist(av: JsRead->V): array of JsRead->V
{
	if(av.tag == JsRead->VUNDEF || av.tag == JsRead->VNULL)
		return array[0] of JsRead->V;
	if(av.tag == JsRead->VOBJ && av.o.nkind == OK_LIST){
		rv := array[av.o.nelem] of JsRead->V;
		for(i := 0; i < av.o.nelem; i++)
			rv[i] = av.o.elems[i];
		return rv;
	}
	n := int numval(getprop(av, "length"));
	if(n < 0)
		n = 0;
	rv2 := array[n] of JsRead->V;
	for(i := 0; i < n; i++)
		rv2[i] = getprop(av, sys->sprint("%d", i));
	return rv2;
}

constructv(g: ref G, rr: ref JsRead->R, fv: JsRead->V, recv: JsRead->V,
           argv: array of JsRead->V): JsRead->V
{
	if(fv.tag == VNATIVE && !isnatctor(fv.b) && fv.b != N_ITER_CTOR)
		typethrow("not a constructor");
	if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_BOUND &&
	   fv.o.tstr == "revoke")
		typethrow("not a constructor");
	if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_BOUND){
		tgb := fv.o.pval;
		if(tgb.tag != JsRead->VFUNC && tgb.tag != VNATIVE &&
		   !(tgb.tag == JsRead->VOBJ &&
		     (tgb.o.nkind == OK_BOUND ||
		      tgb.o.nkind == OK_PROXY)))
			typethrow("not a constructor");
		bnb := fv.o.nelem;
		bargs := array[bnb + len argv] of JsRead->V;
		for(i := 0; i < bnb; i++)
			bargs[i] = fv.o.elems[i];
		for(i = 0; i < len argv; i++)
			bargs[bnb + i] = argv[i];
		if(newtargetv.tag == JsRead->VUNDEF)
			newtargetv = fv;
		return constructv(g, rr, tgb, mkundef(), bargs);
	}
	oldnt := newtargetv;
	if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_PROXY){
		tg := fv.o.pval;
		iscon := tg.tag == JsRead->VFUNC ||
			(tg.tag == VNATIVE && isnatctor(tg.b));
		if(!iscon && tg.tag != JsRead->VOBJ)
			typethrow("proxy target is not a constructor");
		tr := proxytrap(fv, "construct");
		if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
			args := newlist();
			for(i := 0; i < len argv; i++)
				listpush(args, argv[i]);
			three := array[3] of JsRead->V;
			three[0] = fv.o.pval;
			three[1] = mkobj(args);
			three[2] = newtargetv;
			rv := callv(g, rr, tr, fv.o.gfn, three);
			if((rv.tag != JsRead->VOBJ &&
			    rv.tag != JsRead->VFUNC) ||
			   (rv.tag == JsRead->VOBJ &&
			    rv.o.nkind == OK_SYMBOL))
				typethrow("proxy construct must return an object");
			return rv;
		}
		pt := ref JsRead->Obj;
		pt.nkind = OK_PLAIN;
		ntp := newtargetv;
		if(ntp.tag == JsRead->VUNDEF)
			ntp = fv;
		newtargetv = ntp;
		rv := constructv(g, rr, fv.o.pval, mkundef(), argv);
		newtargetv = oldnt;
		if(rv.tag == JsRead->VOBJ)
			return rv;
		return mkobj(pt);
	}
	if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_SUPER){
		kit := fv.o.pval;
		nts := newtargetv;
		if(recv.tag == JsRead->VFUNC || recv.tag == VNATIVE ||
		   (recv.tag == JsRead->VOBJ &&
		    recv.o.nkind == OK_SUPER))
			nts = recv;
		if(recv.tag != JsRead->VOBJ ||
		   recv.o.nkind == OK_SUPER){
			newtargetv = nts;
			recv = newthis();
		}
		newtargetv = nts;
		constructing = 1;
		rv := callv(g, rr, kit, recv, argv);
		constructing = 0;
		newtargetv = oldnt;
		if(rv.tag == JsRead->VOBJ)
			return rv;
		return recv;
	}
	th := ref JsRead->Obj;
	th.nkind = OK_PLAIN;
	nt0 := newtargetv;
	if(nt0.tag == JsRead->VUNDEF)
		nt0 = fv;
	if(fv.tag == JsRead->VFUNC &&
	   (nt0.tag == JsRead->VFUNC || nt0.tag == VNATIVE ||
	    nt0.tag == JsRead->VOBJ)){
		pv := getprop(nt0, "prototype");
		if(pv.tag == JsRead->VOBJ)
			th.proto = pv.o;
	}
	newtargetv = nt0;
	constructing = 1;
	rv2 := callv(g, rr, fv, mkobj(th), argv);
	constructing = 0;
	newtargetv = oldnt;
	if(rv2.tag == JsRead->VOBJ)
		return rv2;
	return mkobj(th);
}

run(g: ref G, rr: ref JsRead->R, f: ref JsRead->Func, args: array of JsRead->V,
    recv: JsRead->V, env: array of ref JsRead->Obj): JsRead->V
{
	if((f.jsmode & 1) == 0){
		if(recv.tag == JsRead->VUNDEF || recv.tag == JsRead->VNULL)
			recv = mkobj(curgobj);
		else if(recv.tag == JsRead->VINT || recv.tag == JsRead->VREAL ||
		   recv.tag == JsRead->VSTR || recv.tag == JsRead->VBOOL ||
		   recv.tag == JsRead->VBIG)
			recv = mkboxprim(recv);
	}
	if(isgen(f))
		return mkgen(g, rr, f, args, recv, env);
	if(isasync(f))
		return asynccall(g, rr, f, args, recv, env);
	return runframe(g, rr, mkframe(f, args, recv, env));
}

mkgen(g: ref G, rr: ref JsRead->R, f: ref JsRead->Func,
      args: array of JsRead->V, recv: JsRead->V,
      env: array of ref JsRead->Obj): JsRead->V
{
	fr := mkframe(f, args, recv, env);
	idx := ngen;
	if(idx >= len gens){
		ng := array[len gens + 8] of ref Frame;
		for(i := 0; i < len gens; i++)
			ng[i] = gens[i];
		gens = ng;
	}
	gens[idx] = fr;
	ngen = idx + 1;
	o := ref JsRead->Obj;
	o.nkind = OK_GEN;
	o.off = idx;
	o.refkind = 0;
	gv := mkobj(o);
	fr.genv = gv;
	{
		runframe(g, rr, fr);
		o.refkind = 3;
	} exception e {
	"g:*" =>
		if(trace)
			sys->print("mkgen suspended\n");
		o.refkind = 1;
	* =>
		if(trace)
			sys->print("mkgen other exception\n");
		o.refkind = 3;
		gens[idx] = nil;
		raise e;
	}
	return gv;
}

gennext(g: ref G, rr: ref JsRead->R, gen: JsRead->V,
        argv: array of JsRead->V, magic: int): JsRead->V
{
	o := gen.o;
	if(o.refkind == 3){
		if(magic == 1 && argv != nil && len argv >= 1)
			return mkresult(argv[0], 1);
		if(magic == 2)
			typethrow("generator is closed");
		return mkresult(mkundef(), 1);
	}
	fr := gens[o.off];
	sent := mkundef();
	if(argv != nil && len argv >= 1)
		sent = argv[0];
	if(o.refkind == 2){
		pushv(fr, sent);
		pushv(fr, mkint(magic));
	}else if(magic != 0){
		o.refkind = 3;
		gens[o.off] = nil;
		if(magic == 2){
			throwval = sent;
			raise "js: throw";
		}
		return mkresult(sent, 1);
	}
	{
		rv := runframe(g, rr, fr);
		o.refkind = 3;
		gens[o.off] = nil;
		return mkresult(rv, 1);
	} exception e {
	"g:*" =>
		o.refkind = 2;
		return mkresult(yieldval, 0);
	* =>
		o.refkind = 3;
		gens[o.off] = nil;
		raise e;
	}
}

mkasyncp(idx: int, p: JsRead->V, mode: int): JsRead->V
{
	o := ref JsRead->Obj;
	o.nkind = OK_ASYNC;
	o.off = idx;
	o.refkind = mode;
	o.pval = p;
	return mkobj(o);
}

asynccall(g: ref G, rr: ref JsRead->R, f: ref JsRead->Func,
          args: array of JsRead->V, recv: JsRead->V,
          env: array of ref JsRead->Obj): JsRead->V
{
	fr := mkframe(f, args, recv, env);
	idx := ngen;
	if(idx >= len gens){
		ng := array[len gens + 8] of ref Frame;
		for(i := 0; i < len gens; i++)
			ng[i] = gens[i];
		gens = ng;
	}
	gens[idx] = fr;
	ngen = idx + 1;
	p := newpromise();
	async_resume(g, rr, idx, mkundef(), 0, p);
	return p;
}

async_resume(g: ref G, rr: ref JsRead->R, idx: int, sent: JsRead->V,
             mode: int, p: JsRead->V)
{
	if(idx < 0 || idx >= len gens || gens[idx] == nil){
		rejectp(p, mkstr("async function is no longer running"));
		return;
	}
	fr := gens[idx];
	ag := fr.genv.tag == JsRead->VOBJ && fr.genv.o.nkind == OK_GEN;
	if(mode != 0){
		fr.pending = sent;
		fr.pendingbad = 1;
	}else
		pushv(fr, sent);
	{
		rv := runframe(g, rr, fr);
		gens[idx] = nil;
		if(ag){
			fr.genv.o.refkind = 3;
			resolvep(p, mkresult(rv, 1));
		}else
			resolvep(p, rv);
	} exception e {
	"a:await" =>
		av := yieldval;
		ap := newpromise();
		resolvep(ap, av);
		cr := mkasyncp(idx, p, 0);
		er := mkasyncp(idx, p, 1);
		attach(ap, cr, er, mkundef());
	"g:yield" =>
		if(ag)
			fr.genv.o.refkind = 2;
		resolvep(p, mkresult(yieldval, 0));
	"js: throw" =>
		gens[idx] = nil;
		rejectp(p, throwval);
		throwval.tag = JsRead->VUNDEF;
	* =>
		gens[idx] = nil;
		rejectp(p, mkerr(E_ERROR, "async function failed"));
	}
}

agennext(g: ref G, rr: ref JsRead->R, gen: JsRead->V,
        argv: array of JsRead->V, magic: int): JsRead->V
{
	o := gen.o;
	p := newpromise();
	if(o.refkind == 3){
		if(magic == 1 && argv != nil && len argv >= 1)
			resolvep(p, mkresult(argv[0], 1));
		else if(magic == 2)
			rejectp(p, mkundef());
		else
			resolvep(p, mkresult(mkundef(), 1));
		return p;
	}
	fr := gens[o.off];
	sent := mkundef();
	if(argv != nil && len argv >= 1)
		sent = argv[0];
	if(o.refkind == 2){
		pushv(fr, sent);
		pushv(fr, mkint(magic));
	}else if(magic != 0){
		o.refkind = 3;
		gens[o.off] = nil;
		if(magic == 2){
			rejectp(p, sent);
			return p;
		}
		resolvep(p, mkresult(sent, 1));
		return p;
	}
	{
		rv := runframe(g, rr, fr);
		o.refkind = 3;
		gens[o.off] = nil;
		resolvep(p, mkresult(rv, 1));
	} exception e {
	"g:yield" =>
		o.refkind = 2;
		resolvep(p, mkresult(yieldval, 0));
	"a:await" =>
		o.refkind = 1;
		ap2 := newpromise();
		resolvep(ap2, yieldval);
		cr := mkasyncp(o.off, p, 0);
		er := mkasyncp(o.off, p, 1);
		attach(ap2, cr, er, mkundef());
	"js: throw" =>
		o.refkind = 3;
		gens[o.off] = nil;
		rejectp(p, throwval);
		throwval.tag = JsRead->VUNDEF;
	* =>
		o.refkind = 3;
		gens[o.off] = nil;
		rejectp(p, mkerr(E_ERROR, "async generator failed"));
	}
	return p;
}

# reuse a frame for a tail call: no Limbo stack growth
reenter(fr: ref Frame, fv: JsRead->V, argv: array of JsRead->V, recv: JsRead->V): int
{
	if(fv.tag != JsRead->VFUNC || isgen(fv.f) || isasync(fv.f))
		return 0;
	nf := fv.f;
	if(trace)
		sys->print("reenter %s nstack%d nargs%d\n", nf.name, nf.nstack, nf.nargs);
	fr.f = nf;
	fr.rr = nf.rr;
	fr.pc = 0;
	fr.sp = 0;
	fr.ncatch = 0;
	# reuse the frame's arrays when they are big enough: a tail-recursive
	# loop must not allocate a frame's worth of memory per iteration
	ns := nf.nstack + 16;
	if(len fr.stk < ns)
		fr.stk = array[ns] of JsRead->V;
	else
		for(i := 0; i < len fr.stk; i++)
			fr.stk[i].tag = JsRead->VUNDEF;
	nl := len nf.locals;
	if(len fr.loc < nl){
		fr.loc = array[nl] of JsRead->V;
		fr.cells = array[nl] of ref JsRead->Obj;
	}else{
		for(i = 0; i < len fr.loc; i++){
			fr.loc[i].tag = JsRead->VUNDEF;
			fr.cells[i] = nil;
		}
	}
	na := nf.nargs;
	if(argv != nil && len argv > na)
		na = len argv;
	if(len fr.args < na){
		fr.args = array[na] of JsRead->V;
		fr.argcells = array[na] of ref JsRead->Obj;
	}else{
		for(i = 0; i < len fr.args; i++){
			fr.args[i].tag = JsRead->VUNDEF;
			fr.argcells[i] = nil;
		}
	}
	for(i = 0; i < na; i++)
		if(argv != nil && i < len argv)
			fr.args[i] = argv[i];
	fr.env = fv.env;
	fr.thisv = recv;
	return 1;
}

closurize(fr: ref Frame, fv: JsRead->V): JsRead->V
{
	if(fv.tag != JsRead->VFUNC || fv.f.nclose <= 0)
		return fv;
	ce := array[fv.f.nclose] of ref JsRead->Obj;
	for(i := 0; i < fv.f.nclose; i++){
		cd := fv.f.closures[i];
		if((cd.flags & 1) != 0){
			if((cd.flags & 2) != 0){
				if(cd.idx < 0 || cd.idx >= len fr.args)
					continue;
				if(fr.argcells[cd.idx] == nil){
					cell := ref JsRead->Obj;
					cell.nkind = OK_REF;
					cell.pval = fr.args[cd.idx];
					fr.argcells[cd.idx] = cell;
				}
				ce[i] = fr.argcells[cd.idx];
			}else{
				if(cd.idx < 0 || cd.idx >= len fr.loc)
					continue;
				if(fr.cells[cd.idx] == nil){
					cell := ref JsRead->Obj;
					cell.nkind = OK_REF;
					cell.pval = fr.loc[cd.idx];
					fr.cells[cd.idx] = cell;
				}
				ce[i] = fr.cells[cd.idx];
			}
		}else if(fr.env != nil && cd.idx >= 0 && cd.idx < len fr.env)
			ce[i] = fr.env[cd.idx];
	}
	fv.env = ce;
	return fv;
}

runframe(g: ref G, rr: ref JsRead->R, fr: ref Frame): JsRead->V
{
	rv: JsRead->V;
	old := curstrict;
	oldfr := curfr;
	curstrict = fr.f.jsmode & 1;
	curfr = fr;
	{
		rv = runframe0(g, rr, fr);
	} exception e {
	"*" =>
		curstrict = old;
		curfr = oldfr;
		raise e;
	}
	curstrict = old;
	curfr = oldfr;
	return rv;
}

runframe0(g: ref G, rr: ref JsRead->R, fr: ref Frame): JsRead->V
{
	if(fr.rr != nil)
		rr = fr.rr;
	for(;;){
	    {
		for(;;){
		if(fr.pendingbad){
			fr.pendingbad = 0;
			throwval = fr.pending;
			raise "js: throw";
		}
		if(fr.pc >= fr.f.bclen)
			vmabort("js: pc past end");
		op := int fr.f.code[fr.pc];
		curop = op;
		curpc = fr.pc;
		if(trace)
			sys->print("[%d %s sp%d]\n", fr.pc, meta->opname(op), fr.sp);
		fr.pc++;
		case kind[op] {
		K_PUSH_I32 =>
			pushv(fr, mkint(op32(fr.f.code, fr.pc)));
			fr.pc += 4;
		K_PUSH_M1 =>
			pushv(fr, mkint(-1));
		K_PUSH_0 =>
			pushv(fr, mkint(0));
		K_PUSH_1 =>
			pushv(fr, mkint(1));
		K_PUSH_2 =>
			pushv(fr, mkint(2));
		K_PUSH_3 =>
			pushv(fr, mkint(3));
		K_PUSH_4 =>
			pushv(fr, mkint(4));
		K_PUSH_5 =>
			pushv(fr, mkint(5));
		K_PUSH_6 =>
			pushv(fr, mkint(6));
		K_PUSH_7 =>
			pushv(fr, mkint(7));
		K_ADD or K_SUB or K_MUL or K_DIV =>
			b := popv(fr);
			a := popv(fr);
			pushv(fr, arith(g, rr, kind[op], a, b));
		K_FCLOSURE8 or K_FCLOSURE =>
			idx: int;
			if(kind[op] == K_FCLOSURE8){
				idx = int fr.f.code[fr.pc];
				fr.pc++;
			}else{
				idx = op32(fr.f.code, fr.pc);
				fr.pc += 4;
			}
			if(idx >= len fr.f.cp)
				vmabort("js: cpool index");
			fv := closurize(fr, fr.f.cp[idx]);
			pushv(fr, fv);
		K_DEFINE_VAR =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 5;
			if(find(g, nm) < 0)
				setg(g, nm, mkundef());
		K_CHECK_DEFINE_VAR =>
			fr.pc += 5;
		K_DEFINE_FUNC =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 5;
			setg(g, nm, popv(fr));
		K_GET_VAR =>
			a := op32(fr.f.code, fr.pc);
			fr.pc += 4;
			gi := -1;
			if(a >= 0 && a < GCMAX && gcagen[a] == gggen)
				gi = gcaslot[a];
			if(gi >= 0 && gi < g.n){
				pushv(fr, g.vals[gi]);
			}else{
				nm := resolveatom(rr, a);
				gi = find(g, nm);
				if(gi < 0){
					throwval = mkerr(E_REF, nm + " is not defined");
					raise "js: throw";
				}
				if(a >= 0 && a < GCMAX){
					gcaslot[a] = gi;
					gcagen[a] = gggen;
				}
				pushv(fr, g.vals[gi]);
			}
		K_PUT_VAR or K_PUT_VAR_INIT =>
			a := op32(fr.f.code, fr.pc);
			fr.pc += 4;
			nv := popv(fr);
			gi := -1;
			if(a >= 0 && a < GCMAX && gcagen[a] == gggen)
				gi = gcaslot[a];
			if(gi >= 0 && gi < g.n){
				g.vals[gi] = nv;
			}else{
				nm := resolveatom(rr, a);
				setg(g, nm, nv);
				gi = find(g, nm);
				if(gi >= 0 && a >= 0 && a < GCMAX){
					gcaslot[a] = gi;
					gcagen[a] = gggen;
				}
			}
		K_EVAL =>
			argc := op16(fr.f.code, fr.pc);
			fr.pc += 4;
			argv := array[argc] of JsRead->V;
			for(i := argc - 1; i >= 0; i--)
				argv[i] = popv(fr);
			fv := popv(fr);
			if(fv.tag == VNATIVE && fv.b == N_EVAL){
				if(argc < 1)
					pushv(fr, mkundef());
				else if(argv[0].tag != JsRead->VSTR)
					pushv(fr, argv[0]);
				else
					pushv(fr, doeval(g, rr, argv[0].s, 1, fr.thisv));
			}else
				pushv(fr, callv(g, rr, fv, mkundef(), argv));
		K_PUT_VAR_STRICT =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			nv := popv(fr);
			if(find(g, nm) < 0){
				throwval = mkerr(E_REF, nm + " is not defined");
				raise "js: throw";
			}
			setg(g, nm, nv);
		K_GET_LOC0 or K_GET_LOC1 or K_GET_LOC2 or K_GET_LOC3 =>
			pushv(fr, locget(fr, kind[op] - K_GET_LOC0));
		K_PUT_LOC0 or K_PUT_LOC1 or K_PUT_LOC2 or K_PUT_LOC3 =>
			locset(fr, kind[op] - K_PUT_LOC0, popv(fr));
		K_SET_LOC0 or K_SET_LOC1 or K_SET_LOC2 or K_SET_LOC3 =>
			locset(fr, kind[op] - K_SET_LOC0, topv(fr));
		K_GET_LOC_CHECK =>
			lv := locget(fr, op16(fr.f.code, fr.pc));
			fr.pc += 2;
			if(isuninit(lv))
				errthrow(E_REF, "Cannot access variable before initialization");
			pushv(fr, lv);
		K_GET_LOC =>
			pushv(fr, locget(fr, op16(fr.f.code, fr.pc)));
			fr.pc += 2;
		K_PUT_LOC =>
			locset(fr, op16(fr.f.code, fr.pc), popv(fr));
			fr.pc += 2;
		K_PUT_LOC_CHECK =>
			li2 := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			if(isuninit(locget(fr, li2)))
				errthrow(E_REF, "Cannot access variable before initialization");
			locset(fr, li2, popv(fr));
		K_CLOSE_LOC =>
			ci := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			if(ci >= 0 && ci < len fr.cells && fr.cells[ci] != nil){
				fr.loc[ci] = fr.cells[ci].pval;
				fr.cells[ci] = nil;
			}
		K_SET_LOC =>
			locset(fr, op16(fr.f.code, fr.pc), topv(fr));
			fr.pc += 2;
		K_GET_ARG0 or K_GET_ARG1 or K_GET_ARG2 or K_GET_ARG3 =>
			pushv(fr, argget(fr, kind[op] - K_GET_ARG0));
		K_PUT_ARG0 or K_PUT_ARG1 or K_PUT_ARG2 or K_PUT_ARG3 =>
			argset(fr, kind[op] - K_PUT_ARG0, popv(fr));
		K_SET_ARG0 or K_SET_ARG1 or K_SET_ARG2 or K_SET_ARG3 =>
			argset(fr, kind[op] - K_SET_ARG0, topv(fr));
		K_GET_ARG =>
			pushv(fr, argget(fr, op16(fr.f.code, fr.pc)));
			fr.pc += 2;
		K_PUT_ARG =>
			argset(fr, op16(fr.f.code, fr.pc), popv(fr));
			fr.pc += 2;
		K_SET_ARG =>
			argset(fr, op16(fr.f.code, fr.pc), topv(fr));
			fr.pc += 2;
		K_PUSH_I8 =>
			n := int fr.f.code[fr.pc];
			fr.pc++;
			if(n >= 128)
				n -= 256;
			pushv(fr, mkint(n));
		K_PUSH_I16 =>
			n := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			if(n >= 32768)
				n -= 65536;
			pushv(fr, mkint(n));
		K_UNDEFINED =>
			pushv(fr, mkundef());
		K_NULL =>
			nv: JsRead->V;
			nv.tag = JsRead->VNULL;
			pushv(fr, nv);
		K_PUSH_FALSE =>
			pushv(fr, mkbool(0));
		K_PUSH_TRUE =>
			pushv(fr, mkbool(1));
		K_PUSH_THIS =>
			pushv(fr, fr.thisv);
		K_PUSH_BIGINT =>
			pushv(fr, mkbig(big op32(fr.f.code, fr.pc)));
			fr.pc += 4;
		K_SPECIAL_OBJECT =>
			so := int fr.f.code[fr.pc];
			fr.pc++;
			if(so == 0 || so == 1){
				o := ref JsRead->Obj;
				o.nkind = OK_LIST;
				o.elems = fr.args;
				o.nelem = len fr.args;
				o.off = len fr.args;
				o.tstr = "@@args";
				pushv(fr, mkobj(o));
			}else if(so == 2){
				nv: JsRead->V;
				nv.tag = JsRead->VFUNC;
				nv.f = fr.f;
				pushv(fr, nv);
			}else if(so == 3){
				pushv(fr, fr.newt);
			}else if(so == 4){
				pushv(fr, getfprop(fr.f, "@@home"));
			}else if(so == 6){
				mo := ref JsRead->Obj;
				mo.nkind = OK_PLAIN;
				mo.nullproto = 1;
				setplain(mo, "url",
					mkstr("file://" + moddir + "/" +
					fr.f.filename));
				pushv(fr, mkobj(mo));
			}else
				pushv(fr, mkundef());
		K_IS_UNDEF or K_IS_NULL =>
			ov := popv(fr);
			if(kind[op] == K_IS_UNDEF)
				pushv(fr, mkbool(ov.tag == JsRead->VUNDEF));
			else
				pushv(fr, mkbool(ov.tag == JsRead->VNULL));
		K_LNOT =>
			ov := popv(fr);
			pushv(fr, mkbool(!truthy(ov)));
		K_INC or K_DEC =>
			ov := popv(fr);
			d := -1;
			dr := -1.0;
			if(kind[op] == K_INC){
				d = 1;
				dr = 1.0;
			}
			if(ov.tag == JsRead->VINT)
				pushv(fr, mkint(ov.b + d));
			else if(ov.tag == JsRead->VBIG)
				pushv(fr, mkbig(ov.bigv + big d));
			else
				pushv(fr, mkreal(numval(ov) + dr));
		K_POST_INC or K_POST_DEC =>
			ov := popv(fr);
			nv: JsRead->V;
			d := -1;
			dr := -1.0;
			if(kind[op] == K_POST_INC){
				d = 1;
				dr = 1.0;
			}
			if(ov.tag == JsRead->VINT)
				nv = mkint(ov.b + d);
			else if(ov.tag == JsRead->VBIG)
				nv = mkbig(ov.bigv + big d);
			else
				nv = mkreal(numval(ov) + dr);
			pushv(fr, ov);
			pushv(fr, nv);
		K_MOD =>
			bv := popv(fr);
			av := popv(fr);
			if(av.tag == JsRead->VBIG || bv.tag == JsRead->VBIG){
				y := tobig(bv);
				if(y == big 0)
					errthrow(E_RANGE, "Division by zero");
				pushv(fr, mkbig(tobig(av) % y));
			}else if(av.tag == JsRead->VINT && bv.tag == JsRead->VINT && bv.b != 0)
				pushv(fr, mkint(av.b % bv.b));
			else{
				x := numval(av);
				y := numval(bv);
				if(y == 0.0)
					pushv(fr, mkreal(0.0));
				else
					pushv(fr, mkreal(x - y * real int (x / y)));
			}
		K_DELETE =>
			kv := popv(fr);
			ov := popv(fr);
			dok := delprop(ov, kv);
			if(dok == 0 && curstrict != 0)
				typethrow("Cannot delete property");
			pushv(fr, mkbool(dok));
		K_REGEXP =>
			fl := popv(fr);
			pt := popv(fr);
			rawl := 0;
			if(fl.tag == JsRead->VSTR && len fl.s >= 2)
				rawl = (int fl.s[0]) | ((int fl.s[1]) << 8);
			bits := 0;
			if((rawl & 1) != 0) bits = bits | 1;
			if((rawl & 2) != 0) bits = bits | 2;
			if((rawl & 4) != 0) bits = bits | 4;
			if((rawl & 8) != 0) bits = bits | 8;
			if((rawl & 16) != 0) bits = bits | 16;
			if((rawl & 32) != 0) bits = bits | 32;
			if((rawl & 64) != 0) bits = bits | 64;
			if((rawl & 256) != 0) bits = bits | 128;
			o := ref JsRead->Obj;
			o.nkind = OK_REGEX;
			o.boxed = strval(pt);
			o.off = bits;
			o.proto = regexproto;
			pushv(fr, mkobj(o));
		K_DELETE_VAR =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			pushv(fr, mkbool(delprop(mkobj(gobjref()), mkstr(nm))));
		K_GET_VAR_UNDEF =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			pushv(fr, getg(g, nm));
		K_SET_LOC_UNINIT =>
			locset(fr, op16(fr.f.code, fr.pc), mkobj(uninitv));
			fr.pc += 2;
		K_SET_NAME =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			if(topv(fr).tag == JsRead->VFUNC)
				topv(fr).f.name = nm;
		K_GET_LOC8 =>
			pushv(fr, locget(fr, int fr.f.code[fr.pc]));
			fr.pc++;
		K_PUT_LOC8 =>
			locset(fr, int fr.f.code[fr.pc], popv(fr));
			fr.pc++;
		K_SET_LOC8 =>
			locset(fr, int fr.f.code[fr.pc], topv(fr));
			fr.pc++;
		K_OBJECT =>
			o := ref JsRead->Obj;
			o.nkind = OK_PLAIN;
			pushv(fr, mkobj(o));
		K_DEFINE_FIELD =>
			if(trace)
				sys->print("dfield atom %d\n", op32(fr.f.code, fr.pc));
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			val := popv(fr);
			if(trace)
				sys->print("dfield %s top tag %d\n", nm, topv(fr).tag);
			setprop(topv(fr), nm, val);
		K_ARRAY_FROM =>
			argc := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			o := ref JsRead->Obj;
			o.nkind = OK_LIST;
			o.elems = array[argc] of JsRead->V;
			for(i := argc - 1; i >= 0; i--)
				o.elems[i] = popv(fr);
			o.nelem = argc;
			pushv(fr, mkobj(o));
		K_PUSH_CONST or K_PUSH_CONST8 =>
			idx: int;
			if(kind[op] == K_PUSH_CONST){
				idx = op32(fr.f.code, fr.pc);
				fr.pc += 4;
			}else{
				idx = int fr.f.code[fr.pc];
				fr.pc++;
			}
			if(idx >= len fr.f.cp)
				vmabort("js: cpool index");
			pushv(fr, fr.f.cp[idx]);
		K_PUSH_ATOM =>
			sv: JsRead->V;
			sv.tag = JsRead->VSTR;
			sv.s = resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			pushv(fr, sv);
		K_PUSH_EMPTY =>
			ev: JsRead->V;
			ev.tag = JsRead->VSTR;
			pushv(fr, ev);
		K_GET_FIELD2 =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			pushv(fr, getprop(topv(fr), nm));
		K_GET_FIELD =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			ov := popv(fr);
			pushv(fr, getprop(ov, nm));
		K_PUT_FIELD =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			val := popv(fr);
			ov := popv(fr);
			setprop(ov, nm, val);
			if(!setok && curstrict != 0)
				typethrow("attempt to set a readonly property");
		K_GET_ARRAY =>
			key := popv(fr);
			ov := popv(fr);
			pushv(fr, getindex(ov, key));
		K_GET_ARRAY_EL2 =>
			ov := fr.stk[fr.sp-2];
			key := fr.stk[fr.sp-1];
			(gok, gev) := fastget(ov, key);
			if(gok == 0)
				fr.stk[fr.sp-1] = gev;
			else
				fr.stk[fr.sp-1] = getindex(ov, key);
		K_GET_ARRAY_EL3 =>
			ov := fr.stk[fr.sp-2];
			key := fr.stk[fr.sp-1];
			(gok3, gev3) := fastget(ov, key);
			if(gok3 == 0)
				pushv(fr, gev3);
			else
				pushv(fr, getindex(ov, key));
		K_IN =>
			ov := popv(fr);
			kv := popv(fr);
			pushv(fr, mkbool(hasprop(ov, propekey(kv), 0)));
		K_PUT_ARRAY_EL =>
			val := popv(fr);
			key := popv(fr);
			ov := popv(fr);
			setok = 1;
			if(faststore(ov, key, val) < 0){
				setindex(ov, key, val);
				if(!setok && curstrict != 0)
					typethrow("attempt to set a readonly property");
			}
		K_TO_PROPKEY =>
			ov := topv(fr);
			if(ov.tag != JsRead->VSTR && ov.tag != JsRead->VOBJ)
				fr.stk[fr.sp-1] = mkstr(strval(ov));
		K_IS_UNDEF_OR_NULL =>
			ov := popv(fr);
			pushv(fr, mkbool(ov.tag == JsRead->VUNDEF || ov.tag == JsRead->VNULL));
		K_GET_LENGTH =>
			ov := popv(fr);
			pushv(fr, getprop(ov, "length"));
		K_IF_TRUE8 or K_IF_FALSE8 =>
			off := int fr.f.code[fr.pc];
			fr.pc++;
			if(off >= 128)
				off -= 256;
			b := truthy(popv(fr));
			if((kind[op] == K_IF_TRUE8 && b) ||
			   (kind[op] == K_IF_FALSE8 && !b))
				fr.pc += off - 1;
		K_IF_FALSE or K_IF_TRUE =>
			diff := op32(fr.f.code, fr.pc);
			fr.pc += 4;
			b := truthy(popv(fr));
			if((kind[op] == K_IF_TRUE && b) || (kind[op] == K_IF_FALSE && !b))
				fr.pc += diff - 4;
		K_GOTO =>
			diff := op32(fr.f.code, fr.pc);
			fr.pc += diff;
		K_CHECK_CTOR =>
			if(fr.newt.tag == JsRead->VUNDEF)
				typethrow("class constructors must be invoked with 'new'");
		K_INIT_CTOR =>
			sv := getfprop(fr.f, "@@super");
			thv := fr.thisv;
			if(thv.tag != JsRead->VOBJ)
				thv = newthis();
			if(sv.tag == JsRead->VFUNC || sv.tag == VNATIVE ||
			   sv.tag == JsRead->VOBJ){
				oldnt2 := newtargetv;
				newtargetv = fr.newt;
				constructing = 1;
				rv2 := callv(g, rr, sv, thv, fr.args);
				constructing = 0;
				newtargetv = oldnt2;
				if(rv2.tag == JsRead->VOBJ)
					thv = rv2;
			}
			fr.thisv = thv;
			pushv(fr, thv);
		K_PUT_LOC_CHECK_INIT =>
			li3 := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			if(!isuninit(locget(fr, li3)))
				errthrow(E_REF, "'this' can be initialized only once");
			locset(fr, li3, popv(fr));
		K_GET_LOC_CHECKTHIS =>
			li4 := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			if(isuninit(locget(fr, li4)))
				errthrow(E_REF, "Cannot access 'this' before initialization");
			pushv(fr, locget(fr, li4));
		K_GET_SUPER =>
			hv := popv(fr);
			if(hv.tag == JsRead->VOBJ){
				if(hv.o.nkind == OK_SUPER)
					pushv(fr, hv.o.pval);
				else if(hv.o.proto != nil)
					pushv(fr, mkobj(hv.o.proto));
				else
					pushv(fr, mknull());
			}else if(hv.tag == JsRead->VFUNC){
				pv := getfprop(hv.f, "@@super");
				if(pv.tag != JsRead->VUNDEF)
					pushv(fr, pv);
				else
					pushv(fr, mkobj(objproto));
			}else if(hv.tag == VNATIVE){
				pushv(fr, mkobj(objproto));
			}else if(hv.tag == JsRead->VNULL){
				pushv(fr, mknull());
			}else
				typethrow("cannot read property of super");
		K_POW =>
			bv := popv(fr);
			av := popv(fr);
			if(av.tag == JsRead->VBIG || bv.tag == JsRead->VBIG){
				n := int tobig(bv);
				if(n < 0)
					errthrow(E_RANGE, "Exponent must be non-negative");
				base := tobig(av);
				r := big 1;
				for(k := 0; k < n; k++)
					r = r * base;
				pushv(fr, mkbig(r));
			}else{
				x := numval(toprim(g, rr, av, "number"));
				n := int numval(toprim(g, rr, bv, "number"));
				if(n < 0)
					pushv(fr, mkreal(1.0 / mathpow(x, -n)));
				else
					pushv(fr, mkreal(mathpow(x, n)));
			}
		K_DEFINE_CLASS =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			cflags := int fr.f.code[fr.pc + 4];
			fr.pc += 5;
			ct := closurize(fr, popv(fr));
			parent := popv(fr);
			po := ref JsRead->Obj;
			po.nkind = OK_PLAIN;
			setplain(po, "constructor", ct);
			markhidden(po, "constructor");
			if(parent.tag == JsRead->VFUNC ||
			   parent.tag == JsRead->VOBJ ||
			   parent.tag == VNATIVE){
				pv := getprop(parent, "prototype");
				if(pv.tag == JsRead->VOBJ)
					po.proto = pv.o;
			}
			if(ct.tag == JsRead->VFUNC)
				setfprop(ct.f, "@@super", parent);
			if(ct.tag == JsRead->VFUNC){
				setfprop(ct.f, "@@home", mkobj(po));
				setfprop(ct.f, "prototype", mkobj(po));
				if(nm != "")
					ct.f.name = nm;
			}
			pushv(fr, ct);
			pushv(fr, mkobj(po));
		K_DEFINE_CLASS_COMPUTED =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			cflags := int fr.f.code[fr.pc + 4];
			fr.pc += 5;
			ct := closurize(fr, popv(fr));
			parent := popv(fr);
			nmv := topv(fr);
			cname := "";
			if(nmv.tag == JsRead->VSTR)
				cname = nmv.s;
			else if(nmv.tag != JsRead->VUNDEF)
				cname = strval(toprim(g, rr, nmv, "string"));
			po := ref JsRead->Obj;
			po.nkind = OK_PLAIN;
			setplain(po, "constructor", ct);
			markhidden(po, "constructor");
			if(parent.tag == JsRead->VFUNC ||
			   parent.tag == JsRead->VOBJ ||
			   parent.tag == VNATIVE){
				pv := getprop(parent, "prototype");
				if(pv.tag == JsRead->VOBJ)
					po.proto = pv.o;
			}
			if(ct.tag == JsRead->VFUNC){
				setfprop(ct.f, "@@super", parent);
				setfprop(ct.f, "@@home", mkobj(po));
				setfprop(ct.f, "prototype", mkobj(po));
				if(cname != "")
					ct.f.name = cname;
			}
			pushv(fr, ct);
			pushv(fr, mkobj(po));
		K_FOR_IN_START =>
			ov := popv(fr);
			ks := newlist();
			collect_forin(ov, ks, 0);
			io := ref JsRead->Obj;
			io.nkind = OK_FORIN;
			io.pval = ov;
			io.elems = ks.elems;
			io.nelem = ks.nelem;
			io.off = 0;
			pushv(fr, mkobj(io));
		K_FOR_IN_NEXT =>
			ev := topv(fr);
			if(ev.tag == JsRead->VOBJ && ev.o.nkind == OK_FORIN &&
			   ev.o.off < ev.o.nelem){
				k := ev.o.elems[ev.o.off];
				ev.o.off++;
				pushv(fr, k);
				pushv(fr, mkbool(0));
			}else{
				pushv(fr, mkundef());
				pushv(fr, mkbool(1));
			}
		K_CHECK_VAR =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			pushv(fr, mkbool(find(g, nm) >= 0));
		K_INC_LOC =>
			li := int fr.f.code[fr.pc];
			fr.pc++;
			lv0 := locget(fr, li);
			if(lv0.tag == JsRead->VBIG)
				locset(fr, li, mkbig(lv0.bigv + big 1));
			else
				locset(fr, li,
					mkint(int numval(lv0) + 1));
		K_SET_NAME_COMPUTED =>
			nv := fr.stk[fr.sp-2];
			fv2 := fr.stk[fr.sp-1];
			if(fv2.tag == JsRead->VFUNC)
				fv2.f.name = strval(nv);
		K_GET_VAR_REF or K_GET_VAR_REF_CHECK =>
			pushv(fr, vrefget(fr, op16(fr.f.code, fr.pc)));
			fr.pc += 2;
		K_PUT_VAR_REF or K_PUT_VAR_REF_CHECK =>
			vrefset(fr, op16(fr.f.code, fr.pc), popv(fr));
			fr.pc += 2;
		K_PUT_VAR_REF_CHECK_INIT =>
			vi := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			vv := popv(fr);
			if(fr.env != nil && vi >= 0 && vi < len fr.env &&
			   fr.env[vi] != nil &&
			   fr.env[vi].pval.tag != JsRead->VUNDEF)
				errthrow(E_REF,
					"variable already initialized");
			vrefset(fr, vi, vv);
		K_SET_VAR_REF =>
			vrefset(fr, op16(fr.f.code, fr.pc), topv(fr));
			fr.pc += 2;
		K_VAR_REF0 or K_VAR_REF1 or K_VAR_REF2 or K_VAR_REF3 =>
			pushv(fr, vrefget(fr, kind[op] - K_VAR_REF0));
		K_PUT_VAR_REF0 or K_PUT_VAR_REF1 or K_PUT_VAR_REF2 or K_PUT_VAR_REF3 =>
			vrefset(fr, kind[op] - K_PUT_VAR_REF0, popv(fr));
		K_SET_VAR_REF0 or K_SET_VAR_REF1 or K_SET_VAR_REF2 or K_SET_VAR_REF3 =>
			vrefset(fr, kind[op] - K_SET_VAR_REF0, topv(fr));
		K_YIELD =>
			yieldval = popv(fr);
			raise "g:yield";
		K_YIELD_STAR =>
			# top of stack is the inner iterator's result object
			res := popv(fr);
			yieldval = getprop(res, "value");
			raise "g:yield";
		K_ASYNC_YIELD_STAR =>
			yieldval = popv(fr);
			raise "g:yield";
		K_INITIAL_YIELD =>
			raise "g:initial";
		K_AWAIT =>
			yieldval = popv(fr);
			raise "a:await";
		K_RETURN_ASYNC =>
			return popv(fr);
		K_GOTO16 =>
			diff := op16(fr.f.code, fr.pc);
			if(diff >= 32768)
				diff -= 65536;
			fr.pc += diff;
		K_TO_OBJECT =>
			ov := topv(fr);
			if(ov.tag == JsRead->VUNDEF)
				typethrow("cannot convert undefined to object");
			if(ov.tag == JsRead->VNULL)
				typethrow("cannot convert null to object");
		K_TYPEOF_IS_FUNC or K_TYPEOF_IS_UNDEF =>
			ov := popv(fr);
			if(kind[op] == K_TYPEOF_IS_FUNC)
				pushv(fr, mkbool(ov.tag == JsRead->VFUNC || ov.tag == VNATIVE ||
					(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_BOUND)));
			else
				pushv(fr, mkbool(ov.tag == JsRead->VUNDEF));
		K_FOR_OF_START =>
			xv := popv(fr);
			if(xv.tag == JsRead->VOBJ && (xv.o.nkind == OK_LIST)){
				io := ref JsRead->Obj;
				io.nkind = OK_ITER;
				io.elems = xv.o.elems;
				io.nelem = xv.o.nelem;
				io.off = 0;
				io.pval = xv;
				pushv(fr, mkobj(io));
				pushv(fr, mknative(N_ITER_NEXTF));
				pushv(fr, mkundef());
			}else if(xv.tag == JsRead->VSTR){
				io := ref JsRead->Obj;
				io.nkind = OK_ITER;
				io.boxed = xv.s;
				io.off = 0;
				io.pval = xv;
				pushv(fr, mkobj(io));
				pushv(fr, mknative(N_ITER_NEXTF));
				pushv(fr, mkundef());
			}else if(xv.tag == JsRead->VOBJ){
				mv := getprop(xv, "@@iterator");
				if(mv.tag == JsRead->VFUNC || mv.tag == VNATIVE){
					it := callv(g, rr, mv, xv, nil);
					nv := getprop(it, "next");
					if(nv.tag != JsRead->VFUNC && nv.tag != VNATIVE)
						typethrow("iterator has no next method");
					pushv(fr, it);
					pushv(fr, nv);
					pushv(fr, mkundef());
				}else{
					nv := getprop(xv, "next");
					if(nv.tag != JsRead->VFUNC && nv.tag != VNATIVE)
						typethrow("value is not iterable");
					pushv(fr, xv);
					pushv(fr, nv);
					pushv(fr, mkundef());
				}
			}else
				typethrow("value is not iterable");
		K_FOR_AWAIT_OF_START =>
			xv2 := popv(fr);
			if(xv2.tag != JsRead->VOBJ && xv2.tag != JsRead->VFUNC)
				typethrow("value is not async iterable");
			mv2 := getprop(xv2, "@@asyncIterator");
			if(mv2.tag != JsRead->VFUNC && mv2.tag != VNATIVE)
				mv2 = getprop(xv2, "@@iterator");
			if(mv2.tag != JsRead->VFUNC && mv2.tag != VNATIVE)
				typethrow("value is not async iterable");
			it2 := callv(g, rr, mv2, xv2, nil);
			nv2 := getprop(it2, "next");
			if(nv2.tag != JsRead->VFUNC && nv2.tag != VNATIVE)
				typethrow("iterator has no next method");
			pushv(fr, it2);
			pushv(fr, nv2);
			pushv(fr, mkundef());
		K_FOR_AWAIT_OF_NEXT =>
			aitv := fr.stk[fr.sp-3];
			anxt := fr.stk[fr.sp-2];
			ares := callv(g, rr, anxt, aitv, nil);
			if(ares.tag == JsRead->VOBJ &&
			   ares.o.nkind == OK_PROMISE){
				pushv(fr, ares);
			}else{
				# sync iterator: for-await awaits the yielded value
				av := mkundef();
				ad := 0;
				if(ares.tag == JsRead->VOBJ){
					av = getprop(ares, "value");
					ad = truthy(getprop(ares, "done"));
				}
				if(!ad && av.tag == JsRead->VOBJ &&
				   av.o.nkind == OK_PROMISE){
					if(av.o.pstate == 2){
						throwval = av.o.pval;
						raise "js: throw";
					}
					if(av.o.pstate == 1)
						av = av.o.pval;
					else
						av = mkundef();
				}
				ro := ref JsRead->Obj;
				ro.nkind = OK_PLAIN;
				setplain(ro, "value", av);
				setplain(ro, "done", mkbool(ad));
				pushv(fr, mkobj(ro));
			}
		K_FOR_OF_NEXT =>
			delta := int fr.f.code[fr.pc];
			fr.pc++;
			ioff := fr.sp - 3 - delta;
			if(trace)
				sys->print("fon sp%d delta%d off%d\n", fr.sp, delta, ioff);
			itv := fr.stk[ioff];
			nxt := fr.stk[ioff+1];
			val: JsRead->V;
			val = mkundef();
			done := 1;
			if(itv.tag == JsRead->VOBJ && itv.o.nkind == OK_ITER){
				o := itv.o;
				if(o.pval.tag == JsRead->VOBJ && o.pval.o.nkind == OK_LIST){
					if(o.off < o.nelem){
						val = o.elems[o.off];
						o.off++;
						done = 0;
					}
				}else if(o.pval.tag == JsRead->VSTR){
					if(o.off < len o.boxed){
						val = mkstr(o.boxed[o.off:o.off+1]);
						o.off++;
						done = 0;
					}
				}
			}else if(itv.tag == JsRead->VOBJ || itv.tag == JsRead->VFUNC){
				res := callv(g, rr, nxt, itv, nil);
				if(res.tag == JsRead->VOBJ){
					val = getprop(res, "value");
					done = truthy(getprop(res, "done"));
				}
			}
			if(done)
				fr.stk[ioff] = mkundef();
			pushv(fr, val);
			pushv(fr, mkbool(done));
		K_ITER_NEXT =>
			val := popv(fr);
			nxt := fr.stk[fr.sp-2];
			itv := fr.stk[fr.sp-3];
			res := callv(g, rr, nxt, itv, array[1] of {* => val});
			pushv(fr, res);
		K_ITER_CALL =>
			flg := int fr.f.code[fr.pc];
			fr.pc++;
			itv := fr.stk[fr.sp-4];
			val := fr.stk[fr.sp-1];
			nm := "return";
			if((flg & 1) != 0)
				nm = "throw";
			mv := getprop(itv, nm);
			if(mv.tag == JsRead->VUNDEF || mv.tag == JsRead->VNULL){
				pushv(fr, mkbool(1));
			}else{
				rv: JsRead->V;
				if((flg & 2) != 0)
					rv = callv(g, rr, mv, itv, nil);
				else
					rv = callv(g, rr, mv, itv,
						array[1] of {* => val});
				fr.stk[fr.sp-1] = rv;
				pushv(fr, mkbool(0));
			}
		K_ITER_VALUE_DONE =>
			res := popv(fr);
			val: JsRead->V;
			val = mkundef();
			done := 1;
			if(res.tag == JsRead->VOBJ){
				val = getprop(res, "value");
				done = truthy(getprop(res, "done"));
			}
			pushv(fr, val);
			pushv(fr, mkbool(done));
		K_ITER_CLOSE =>
			itv := fr.stk[fr.sp-3];
			if(itv.tag == JsRead->VOBJ && itv.o.nkind == OK_ITER)
				fr.sp -= 3;
			else if(itv.tag == JsRead->VOBJ || itv.tag == JsRead->VFUNC){
				rv := getprop(itv, "return");
				if(rv.tag == JsRead->VFUNC || rv.tag == VNATIVE)
					callv(g, rr, rv, itv, nil);
				fr.sp -= 3;
			}else
				fr.sp -= 3;
		K_MAKE_VAR_REF =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			pushv(fr, mkref(nm, 0, 0));
			pushv(fr, mkundef());
		K_MAKE_LOC_REF or K_MAKE_ARG_REF =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			idx := op16(fr.f.code, fr.pc + 4);
			fr.pc += 6;
			rk := 2;
			if(kind[op] == K_MAKE_LOC_REF)
				rk = 1;
			pushv(fr, mkref(nm, rk, idx));
			pushv(fr, mkundef());
		K_MAKE_VAR_REF_REF =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			idx := op16(fr.f.code, fr.pc + 4);
			fr.pc += 6;
			pushv(fr, mkref(nm, 3, idx));
			pushv(fr, mkstr(nm));
		K_GET_REF_VALUE =>
			base := fr.stk[fr.sp-2];
			if(base.tag == JsRead->VOBJ && base.o.nkind == OK_REF)
				pushv(fr, refget(g, fr, base));
			else if(base.tag == JsRead->VUNDEF)
				typethrow("undefined variable reference");
			else
				pushv(fr, getprop(base, strval(fr.stk[fr.sp-1])));
		K_PUT_REF_VALUE =>
			val := popv(fr);
			nmv := popv(fr);
			base := popv(fr);
			if(base.tag == JsRead->VOBJ && base.o.nkind == OK_REF)
				refset(g, fr, base, val);
			else if(base.tag == JsRead->VUNDEF){
				nm := strval(nmv);
				if(find(g, nm) < 0){
					throwval = mkerr(E_REF, nm + " is not defined");
					raise "js: throw";
				}
				setg(g, nm, val);
			}else
				setprop(base, strval(nmv), val);
		K_ROT3L =>
			tmp := fr.stk[fr.sp-3];
			fr.stk[fr.sp-3] = fr.stk[fr.sp-2];
			fr.stk[fr.sp-2] = fr.stk[fr.sp-1];
			fr.stk[fr.sp-1] = tmp;
		K_ROT3R =>
			tmp := fr.stk[fr.sp-1];
			fr.stk[fr.sp-1] = fr.stk[fr.sp-2];
			fr.stk[fr.sp-2] = fr.stk[fr.sp-3];
			fr.stk[fr.sp-3] = tmp;
		K_ROT4L =>
			tmp := fr.stk[fr.sp-4];
			fr.stk[fr.sp-4] = fr.stk[fr.sp-3];
			fr.stk[fr.sp-3] = fr.stk[fr.sp-2];
			fr.stk[fr.sp-2] = fr.stk[fr.sp-1];
			fr.stk[fr.sp-1] = tmp;
		K_AND or K_OR or K_XOR or K_SHL or K_SAR or K_SHR =>
			bv := popv(fr);
			av := popv(fr);
			if(av.tag == JsRead->VBIG || bv.tag == JsRead->VBIG){
				if((av.tag == JsRead->VBIG) != (bv.tag == JsRead->VBIG))
					typethrow("Cannot mix BigInt and other types");
				xb := tobig(av);
				yb := tobig(bv);
				if(kind[op] == K_AND)
					xb = xb & yb;
				else if(kind[op] == K_OR)
					xb = xb | yb;
				else if(kind[op] == K_XOR)
					xb = xb ^ yb;
				else if(kind[op] == K_SHL)
					xb = xb << int yb;
				else
					xb = xb >> int yb;
				pushv(fr, mkbig(xb));
				continue;
			}
			x := int numval(toprim(g, rr, av, "number"));
			y := int numval(toprim(g, rr, bv, "number"));
			if(kind[op] == K_AND)
				x = x & y;
			else if(kind[op] == K_OR)
				x = x | y;
			else if(kind[op] == K_XOR)
				x = x ^ y;
			else if(kind[op] == K_SHL)
				x = x << (y & 31);
			else if(kind[op] == K_SAR)
				x = x >> (y & 31);
			else
				x = (x >> (y & 31)) & ~(-1 << (32 - (y & 31)));
			pushv(fr, mkint(x));
		K_NOT =>
			ov := toprim(g, rr, popv(fr), "number");
			pushv(fr, mkint(~int numval(ov)));
		K_DEFINE_ARRAY_EL =>
			val := fr.stk[fr.sp-1];
			key := fr.stk[fr.sp-2];
			ov := fr.stk[fr.sp-3];
			if(ov.tag == JsRead->VOBJ && ov.o.nkind == OK_LIST){
				i := int numval(key);
				o := ov.o;
				for(j9 := o.nelem; j9 < i && j9 < 1000000; j9++){
					setplain(o, holekey(j9), mkbool(1));
					listpush(o, mkundef());
				}
				while(i >= o.nelem && i < 1000000)
					listpush(o, mkundef());
				if(i >= 0 && i < o.nelem){
					if(o.takind != 0)
						val = tacoerce(o.takind, val);
					o.elems[i] = val;
				}
			}else{
				setprop(ov, propekey(key), val);
				if(!setok && curstrict != 0)
					typethrow("attempt to set a readonly property");
			}
			fr.sp--;
		K_APPEND =>
			enum := popv(fr);
			pv9 := popv(fr);
			arr := topv(fr);
			pos := int numval(pv9);
			if(arr.tag == JsRead->VOBJ && arr.o.nkind == OK_LIST){
				o := arr.o;
				if(enum.tag == JsRead->VOBJ && enum.o.nkind == OK_LIST){
					for(i := 0; i < enum.o.nelem; i++)
						listsetat(o, pos + i,
							enum.o.elems[i]);
					pos += enum.o.nelem;
				}else if(enum.tag == JsRead->VSTR){
					for(i := 0; i < len enum.s; i++)
						listsetat(o, pos + i,
							mkstr(enum.s[i:i+1]));
					pos += len enum.s;
				}else{
					iv2 := getprop(enum, "@@iterator");
					if(iv2.tag == JsRead->VFUNC ||
					   iv2.tag == VNATIVE){
						it2 := callv(g, rr, iv2,
							enum, nil);
						for(;;){
							nx2 := getprop(it2,
								"next");
							mv2 := callv(g, rr, nx2,
								it2, nil);
							if(truthy(getprop(mv2,
							   "done")))
								break;
							listsetat(o, pos,
							   getprop(mv2,
							   "value"));
							pos++;
						}
					}else{
						listsetat(o, pos, enum);
						pos++;
					}
				}
			}
			pushv(fr, mkint(pos));
		K_COPY_DATA =>
			mask := int fr.f.code[fr.pc];
			fr.pc++;
			tgt := fr.stk[fr.sp-1-(mask & 3)];
			src := fr.stk[fr.sp-1-((mask >> 2) & 7)];
			exc := fr.stk[fr.sp-1-((mask >> 5) & 7)];
			if(tgt.tag == JsRead->VOBJ && src.tag == JsRead->VOBJ){
				so := src.o;
				if(so.nkind == OK_LIST){
					for(i := 0; i < so.nelem; i++)
						setprop(tgt, sys->sprint("%d", i), so.elems[i]);
				}else if(so.nkind == OK_PLAIN){
					for(i := 0; i < so.nprop; i++){
						nm := so.props[i].name;
						if((so.props[i].flags & P_NONENUM) != 0)
							continue;
						skip := 0;
						if(exc.tag == JsRead->VOBJ &&
						   exc.o.nkind == OK_LIST){
							for(j := 0; j < exc.o.nelem; j++)
								if(strval(exc.o.elems[j]) == nm)
									skip = 1;
						}else if(exc.tag == JsRead->VOBJ &&
						   hasplain(exc.o, nm))
							skip = 1;
						if(!skip)
							setprop(tgt, nm, getprop(src, nm));
					}
				}
			}
		K_DEFINE_METHOD =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fl := int fr.f.code[fr.pc + 4];
			fr.pc += 5;
			val := popv(fr);
			ov := topv(fr);
			if(val.tag == JsRead->VFUNC){
				val.f.name = nm;
				setfprop(val.f, "@@home", ov);
			}
			if((fl & 3) == 0){
				if(ov.tag == JsRead->VFUNC)
					setfprop(ov.f, nm, val);
				else
					setprop(ov, nm, val);
			}else{
				pva: JsRead->V;
				if(ov.tag == JsRead->VOBJ)
					pva = getplain(ov.o, nm);
				else
					pva = getfprop(ov.f, nm);
				ao: ref JsRead->Obj;
				if(pva.tag == JsRead->VOBJ && pva.o.nkind == OK_ACCESSOR)
					ao = pva.o;
				else{
					ao = ref JsRead->Obj;
					ao.nkind = OK_ACCESSOR;
					if(ov.tag == JsRead->VOBJ)
						setplain(ov.o, nm, mkobj(ao));
					else
						setfprop(ov.f, nm, mkobj(ao));
				}
				if((fl & 3) == 1)
					ao.gfn = val;
				else
					ao.sfn = val;
			}
			if((fl & 4) == 0){
				if(ov.tag == JsRead->VOBJ)
					markhidden(ov.o, nm);
				else if(ov.tag == JsRead->VFUNC)
					markhiddenf(ov.f, nm);
			}
		K_PRIVATE_SYMBOL =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			fr.pc += 4;
			privcount++;
			so2 := ref JsRead->Obj;
			so2.nkind = OK_SYMBOL;
			so2.boxed = "#priv:" + nm + ":" + sys->sprint("%d", privcount);
			pushv(fr, mkobj(so2));
		K_DEFINE_PRIVATE_FIELD =>
			val := popv(fr);
			sym := popv(fr);
			ov := topv(fr);
			k := pvkey(sym);
			if(k != ""){
				if(ov.tag == JsRead->VOBJ){
					setplain(ov.o, k, val);
					markhidden(ov.o, k);
				}else if(ov.tag == JsRead->VFUNC){
					setfprop(ov.f, k, val);
					markhiddenf(ov.f, k);
				}
			}
		K_GET_PRIVATE_FIELD =>
			sym := popv(fr);
			ov := popv(fr);
			pushv(fr, getpriv(ov, sym));
		K_PUT_PRIVATE_FIELD =>
			sym := popv(fr);
			val := popv(fr);
			ov := popv(fr);
			k := pvkey(sym);
			if(ov.tag == JsRead->VOBJ && k != "" && hasplain(ov.o, k))
				setplain(ov.o, k, val);
			else if(ov.tag == JsRead->VFUNC && k != "" && hasfprop(ov.f, k))
				setfprop(ov.f, k, val);
			else
				typethrow("cannot write private member to an object whose class did not declare it");
		K_ADD_BRAND =>
			brand := popv(fr);
			ov := popv(fr);
			addbrand(ov, brand);
		K_CHECK_BRAND =>
			brand := fr.stk[fr.sp - 1];
			ov := fr.stk[fr.sp - 2];
			if(!hasbrand(ov, brand))
				typethrow("invalid brand on object");
		K_PRIVATE_IN =>
			nmv := popv(fr);
			ov := popv(fr);
			ok := 0;
			if(ov.tag == JsRead->VOBJ || ov.tag == JsRead->VFUNC){
				if(nmv.tag == JsRead->VOBJ && nmv.o.nkind == OK_SYMBOL)
					ok = hasplain(ov.o, nmv.o.boxed);
				else if(ov.tag == JsRead->VOBJ && nmv.tag == JsRead->VOBJ &&
					nmv.o.nkind == OK_SYMBOL)
					ok = hasplain(ov.o, nmv.o.boxed);
				else if(nmv.tag == JsRead->VFUNC || nmv.tag == VNATIVE)
					ok = hasbrand(ov, nmv);
			}else
				typethrow("invalid 'in' operand");
			pushv(fr, mkbool(ok));
		K_WITH_GET_VAR or K_WITH_PUT_VAR or K_WITH_DELETE_VAR or
		K_WITH_MAKE_REF or K_WITH_GET_REF =>
			base := fr.pc;
			wnm := resolveatom(rr, op32(fr.f.code, fr.pc));
			wdiff := op32(fr.f.code, fr.pc + 4);
			wise := int fr.f.code[fr.pc + 8];
			fr.pc += 9;
			wobj := fr.stk[fr.sp - 1];
			whit := hasprop(wobj, wnm, 0);
			if(whit && wise != 0 && !scopable(wobj, wnm))
				whit = 0;
			if(whit){
				k := kind[op];
				if(k == K_WITH_GET_VAR)
					fr.stk[fr.sp - 1] = getprop(wobj, wnm);
				else if(k == K_WITH_PUT_VAR){
					wval := fr.stk[fr.sp - 2];
					setprop(wobj, wnm, wval);
					fr.sp -= 2;
				}else if(k == K_WITH_DELETE_VAR)
					fr.stk[fr.sp - 1] = mkbool(delprop(wobj, mkstr(wnm)));
				else if(k == K_WITH_MAKE_REF)
					pushv(fr, mkstr(wnm));
				else
					pushv(fr, getprop(wobj, wnm));
				fr.pc = base + wdiff + 4;
			}else
				fr.sp--;
		K_NIP =>
			if(fr.sp < 2)
				vmabort("js: stack underflow");
			fr.stk[fr.sp - 2] = fr.stk[fr.sp - 1];
			fr.sp--;
		K_SWAP2 =>
			if(fr.sp >= 4){
				i2 := fr.sp - 1;
				t1 := fr.stk[i2 - 1];
				t2 := fr.stk[i2];
				fr.stk[i2 - 1] = fr.stk[i2 - 3];
				fr.stk[i2] = fr.stk[i2 - 2];
				fr.stk[i2 - 3] = t1;
				fr.stk[i2 - 2] = t2;
			}
		K_SET_PROTO =>
			pv := popv(fr);
			ov5 := topv(fr);
			if(ov5.tag == JsRead->VOBJ){
				if(pv.tag == JsRead->VOBJ)
					ov5.o.proto = pv.o;
				else if(pv.tag == JsRead->VNULL)
					ov5.o.proto = nil;
			}
		K_ADD_LOC =>
			li := int fr.f.code[fr.pc];
			fr.pc++;
			locset(fr, li, arith(g, rr, K_ADD, locget(fr, li), popv(fr)));
		K_REST =>
			first := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			ro := ref JsRead->Obj;
			ro.nkind = OK_LIST;
			nr := len fr.args - first;
			if(nr < 0)
				nr = 0;
			ro.elems = array[nr] of JsRead->V;
			for(i := 0; i < nr; i++)
				ro.elems[i] = fr.args[first + i];
			ro.nelem = nr;
			pushv(fr, mkobj(ro));
		K_ITER_CHECK_OBJECT =>
			if(topv(fr).tag != JsRead->VOBJ &&
			   topv(fr).tag != JsRead->VFUNC &&
			   topv(fr).tag != VNATIVE)
				typethrow("iterator must return an object");
		K_CHECK_CTOR_RETURN =>
			tv := topv(fr);
			if(tv.tag == JsRead->VOBJ || tv.tag == JsRead->VFUNC ||
			   tv.tag == VNATIVE)
				pushv(fr, mkbool(0));
			else if(tv.tag == JsRead->VUNDEF)
				pushv(fr, mkbool(1));
			else
				typethrow("derived class constructor must return an object or undefined");
		K_SET_HOME_OBJECT =>
			if(fr.sp >= 2 && topv(fr).tag == JsRead->VFUNC)
				setfprop(topv(fr).f, "@@home", fr.stk[fr.sp - 2]);
		K_GET_SUPER_VALUE =>
			kv := popv(fr);
			pv := popv(fr);
			popv(fr);
			pushv(fr, getprop(pv, propekey(kv)));
		K_PUT_SUPER_VALUE =>
			val := popv(fr);
			kv := popv(fr);
			ov6 := popv(fr);
			popv(fr);
			setprop(ov6, propekey(kv), val);
		K_APPLY =>
			mg := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			av := popv(fr);
			tv2 := popv(fr);
			fv2 := popv(fr);
			argv2 := arglist(av);
			if((mg & 1) != 0){
				if(fv2.tag == JsRead->VOBJ &&
				   fv2.o.nkind == OK_SUPER)
					pushv(fr, constructv(g, rr, fv2,
						fr.thisv, argv2));
				else
					pushv(fr, constructv(g, rr, fv2,
						tv2, argv2));
			}else
				pushv(fr, callv(g, rr, fv2, tv2, argv2));
		K_APPLY_EVAL =>
			ai := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			av := popv(fr);
			fv2 := popv(fr);
			argv2 := arglist(av);
			pushv(fr, callv(g, rr, fv2, mkundef(), argv2));
		K_IMPORT or K_IMPORT_DEFER or K_IMPORT_SOURCE =>
			ov2 := popv(fr);	# import options
			spv := popv(fr);
			pr := newpromise();
			ph := 0;
			if(kind[op] == K_IMPORT_DEFER)
				ph = 1;
			else if(kind[op] == K_IMPORT_SOURCE)
				ph = 2;
			{
				importinto(g, rr, spv, ov2, pr, ph);
			} exception e {
			"js: throw" =>
				rejectp(pr, throwval);
				throwval.tag = JsRead->VUNDEF;
			"*" =>
				rejectp(pr,
				  mkerr(E_ERROR, "module evaluation failed"));
			}
			pushv(fr, pr);
		K_DEFINE_METHOD_COMPUTED =>
			fl2 := int fr.f.code[fr.pc];
			fr.pc++;
			mval := popv(fr);
			kv2 := popv(fr);
			ovm := topv(fr);
			mnm := propekey(kv2);
			if(mnm == "prototype" && ovm.tag == JsRead->VFUNC)
				typethrow("Cannot redefine property: prototype");
			if(mval.tag == JsRead->VFUNC){
				mval.f.name = mnm;
				setfprop(mval.f, "@@home", ovm);
			}
			if((fl2 & 3) == 0){
				if(ovm.tag == JsRead->VFUNC)
					setfprop(ovm.f, mnm, mval);
				else
					setprop(ovm, mnm, mval);
			}else{
				pv2: JsRead->V;
				if(ovm.tag == JsRead->VOBJ)
					pv2 = getplain(ovm.o, mnm);
				else
					pv2 = getfprop(ovm.f, mnm);
				ao2: ref JsRead->Obj;
				if(pv2.tag == JsRead->VOBJ && pv2.o.nkind == OK_ACCESSOR)
					ao2 = pv2.o;
				else{
					ao2 = ref JsRead->Obj;
					ao2.nkind = OK_ACCESSOR;
					if(ovm.tag == JsRead->VOBJ)
						setplain(ovm.o, mnm, mkobj(ao2));
					else
						setfprop(ovm.f, mnm, mkobj(ao2));
				}
				if((fl2 & 3) == 1)
					ao2.gfn = mval;
				else
					ao2.sfn = mval;
			}
			if((fl2 & 4) == 0){
				if(ovm.tag == JsRead->VOBJ)
					markhidden(ovm.o, mnm);
				else if(ovm.tag == JsRead->VFUNC)
					markhiddenf(ovm.f, mnm);
			}
		K_TAIL_CALL =>
			argc := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			argv := array[argc] of JsRead->V;
			for(i := argc - 1; i >= 0; i--)
				argv[i] = popv(fr);
			fv := popv(fr);
			if(reenter(fr, fv, argv, mkundef()))
				continue;
			return callv(g, rr, fv, mkundef(), argv);
		K_GOTO8 =>
			off := int fr.f.code[fr.pc];
			fr.pc++;
			if(off >= 128)
				off -= 256;
			fr.pc += off - 1;
		K_LT or K_LTE or K_GT or K_GTE =>
			bv := popv(fr);
			av := popv(fr);
			res := 0;
			if(av.tag == JsRead->VSTR && bv.tag == JsRead->VSTR){
				c := strcmp2(av.s, bv.s);
				case kind[op] {
				K_LT => res = c < 0;
				K_LTE => res = c <= 0;
				K_GT => res = c > 0;
				K_GTE => res = c >= 0;
				}
			}else if(av.tag == JsRead->VBIG || bv.tag == JsRead->VBIG){
				aw := av.tag == JsRead->VBIG &&
					av.g != nil && av.g.w != 0;
				bw := bv.tag == JsRead->VBIG &&
					bv.g != nil && bv.g.w != 0;
				if(aw || bw){
					ag := av.g;
					bg := bv.g;
					if(!aw)
						ag = wbfrombig(tobig(av));
					if(!bw)
						bg = wbfrombig(tobig(bv));
					c := wbcmp(ag, bg);
					case kind[op] {
					K_LT => res = c < 0;
					K_LTE => res = c <= 0;
					K_GT => res = c > 0;
					K_GTE => res = c >= 0;
					}
				}else{
					x := tobig(av);
					y := tobig(bv);
					case kind[op] {
					K_LT => res = x < y;
					K_LTE => res = x <= y;
					K_GT => res = x > y;
					K_GTE => res = x >= y;
					}
				}
			}else{
				x := numval(toprim(g, rr, av, "number"));
				y := numval(toprim(g, rr, bv, "number"));
				if(!isnanx(x) && !isnanx(y)){
					case kind[op] {
					K_LT => res = x < y;
					K_LTE => res = x <= y;
					K_GT => res = x > y;
					K_GTE => res = x >= y;
					}
				}
			}
			pushv(fr, mkbool(res));
		K_EQ or K_NEQ or K_SEQ or K_SNE =>
			bv := popv(fr);
			av := popv(fr);
			eq := veq(av, bv);
			if(kind[op] == K_EQ || kind[op] == K_NEQ){
				if(av.tag == JsRead->VBIG && (bv.tag == JsRead->VINT ||
				   bv.tag == JsRead->VREAL || bv.tag == JsRead->VBOOL))
					eq = av.bigv == tobig(bv);
				else if(bv.tag == JsRead->VBIG && (av.tag == JsRead->VINT ||
					av.tag == JsRead->VREAL || av.tag == JsRead->VBOOL))
					eq = tobig(av) == bv.bigv;
			}
			if(kind[op] == K_NEQ || kind[op] == K_SNE)
				eq = !eq;
			pushv(fr, mkbool(eq));
		K_DEC_LOC =>
			idx := int fr.f.code[fr.pc];
			fr.pc++;
			lv1 := locget(fr, idx);
			if(lv1.tag == JsRead->VBIG)
				locset(fr, idx, mkbig(lv1.bigv - big 1));
			else
				locset(fr, idx,
					mkint(int numval(lv1) - 1));
		K_TYPEOF =>
			o := popv(fr);
			ts := "object";
			case o.tag {
			JsRead->VUNDEF => ts = "undefined";
			JsRead->VNULL => ts = "object";
			JsRead->VBOOL => ts = "boolean";
			JsRead->VINT or JsRead->VREAL => ts = "number";
			JsRead->VBIG => ts = "bigint";
			JsRead->VSTR => ts = "string";
			JsRead->VFUNC or VNATIVE => ts = "function";
			JsRead->VOBJ =>
				if(o.o.nkind == OK_BOUND ||
				   o.o.nkind == OK_PROXY)
					ts = "function";
				else if(o.o.nkind == OK_SYMBOL)
					ts = "symbol";
			}
			pushv(fr, mkstr(ts));
		K_THROW =>
			throwval = popv(fr);
			raise "js: throw";
		K_THROW_ERROR =>
			nm := resolveatom(rr, op32(fr.f.code, fr.pc));
			ty := int fr.f.code[fr.pc + 4];
			fr.pc += 5;
			if(ty == 0)
				throwval = mkerr(E_TYPE, nm + " is read-only");
			else if(ty == 1)
				throwval = mkerr(E_SYNTAX, nm + " redeclared");
			else
				throwval = mkerr(E_REF, nm + " is not initialized");
			raise "js: throw_error";
		K_CATCH =>
			opos := fr.pc;
			diff := op32(fr.f.code, fr.pc);
			fr.pc += 4;
			if(fr.ncatch < len fr.catchsp){
				co := ref JsRead->Obj;
				co.nkind = OK_CATCH;
				co.off = opos + diff;
				pushv(fr, mkobj(co));
				fr.catchpc[fr.ncatch] = opos + diff;
				fr.catchsp[fr.ncatch] = fr.sp;
				fr.ncatch++;
			}
		K_NIP_CATCH =>
			if(fr.ncatch > 0){
				fr.ncatch--;
				if(fr.sp >= 2 && fr.stk[fr.sp-2].tag == JsRead->VOBJ &&
				   fr.stk[fr.sp-2].o.nkind == OK_CATCH){
					fr.stk[fr.sp-2] = fr.stk[fr.sp-1];
					fr.sp--;
				}else if(fr.sp >= 1 &&
					fr.stk[fr.sp-1].tag == JsRead->VOBJ &&
					fr.stk[fr.sp-1].o.nkind == OK_CATCH)
					fr.sp--;
				else
					popv(fr);
			}
		K_GOSUB =>
			opos := fr.pc;
			diff := op32(fr.f.code, fr.pc);
			pushv(fr, mkint(opos + 4));
			fr.pc = opos + diff;
		K_RET =>
			rv := popv(fr);
			if(rv.tag != JsRead->VINT)
				vmabort("js: bad ret");
			fr.pc = rv.b;
		K_CALL_CTOR =>
			argc := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			argv := array[argc] of JsRead->V;
			for(i := argc - 1; i >= 0; i--)
				argv[i] = popv(fr);
			ntv := popv(fr);	# new target
			fv := popv(fr);
			if(fv.tag == VNATIVE && !isnatctor(fv.b) &&
			   fv.b != N_ITER_CTOR)
				typethrow("not a constructor");
			if(fv.tag == JsRead->VOBJ &&
			   fv.o.nkind == OK_BOUND &&
			   fv.o.tstr == "revoke")
				typethrow("not a constructor");
			if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_PROXY){
				tg2 := fv.o.pval;
				if(tg2.tag != JsRead->VFUNC &&
				   !(tg2.tag == VNATIVE && isnatctor(tg2.b)) &&
				   tg2.tag != JsRead->VOBJ)
					typethrow("proxy target is not a constructor");
				tr := proxytrap(fv, "construct");
				if(tr.tag == JsRead->VFUNC || tr.tag == VNATIVE){
					args := newlist();
					for(i := 0; i < argc; i++)
						listpush(args, argv[i]);
					three := array[3] of JsRead->V;
					three[0] = fv.o.pval;
					three[1] = mkobj(args);
					three[2] = ntv;
					rv9 := callv(g, rr, tr, fv.o.gfn,
						three);
					if((rv9.tag != JsRead->VOBJ &&
					    rv9.tag != JsRead->VFUNC) ||
					   (rv9.tag == JsRead->VOBJ &&
					    rv9.o.nkind == OK_SYMBOL))
						typethrow("proxy construct must return an object");
					pushv(fr, rv9);
					continue;
				}
				# no construct trap: Construct(target, args, newTarget)
				oldntp := newtargetv;
				newtargetv = ntv;
				rvp := constructv(g, rr, fv.o.pval,
					mkundef(), argv);
				newtargetv = oldntp;
				pushv(fr, rvp);
				continue;
			}
			if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_SUPER){
				kit := fv.o.pval;
				oldnt2 := newtargetv;
				newtargetv = ntv;
				thv := fr.thisv;
				if(thv.tag != JsRead->VOBJ)
					thv = newthis();
				constructing = 1;
				rv := callv(g, rr, kit, thv, argv);
				constructing = 0;
				newtargetv = oldnt2;
				if(rv.tag == JsRead->VOBJ)
					pushv(fr, rv);
				else
					pushv(fr, thv);
				continue;
			}
			if(fv.tag == JsRead->VOBJ && fv.o.nkind == OK_BOUND){
				target := fv.o.pval;
				nb := fv.o.nelem;
				na := nb + argc;
				args := array[na] of JsRead->V;
				for(i := 0; i < nb; i++)
					args[i] = fv.o.elems[i];
				for(i = 0; i < argc; i++)
					args[nb + i] = argv[i];
				th := ref JsRead->Obj;
				th.nkind = OK_PLAIN;
				if(target.tag == JsRead->VFUNC){
					pv := getprop(target, "prototype");
					if(pv.tag == JsRead->VOBJ)
						th.proto = pv.o;
				}
				oldnt := newtargetv;
				newtargetv = target;
				constructing = 1;
				rv := callv(g, rr, target, mkobj(th), args);
				constructing = 0;
				newtargetv = oldnt;
				if(rv.tag == JsRead->VOBJ || rv.tag == JsRead->VFUNC)
					pushv(fr, rv);
				else
					pushv(fr, mkobj(th));
				continue;
			}
			this := ref JsRead->Obj;
			this.nkind = OK_PLAIN;
			if(fv.tag == JsRead->VFUNC){
				pv := getprop(fv, "prototype");
				if(pv.tag == JsRead->VOBJ)
					this.proto = pv.o;
			}
			oldnt3 := newtargetv;
			newtargetv = ntv;
			constructing = 1;
			rv := callv(g, rr, fv, mkobj(this), argv);
			constructing = 0;
			newtargetv = oldnt3;
			if(rv.tag == JsRead->VOBJ || rv.tag == JsRead->VFUNC)
				pushv(fr, rv);
			else
				pushv(fr, mkobj(this));
		K_CALL_METHOD or K_TAIL_CALL_METHOD =>
			argc := op16(fr.f.code, fr.pc);
			fr.pc += 2;
			argv := array[argc] of JsRead->V;
			for(i := argc - 1; i >= 0; i--)
				argv[i] = popv(fr);
			fv := popv(fr);
			recv := popv(fr);
			if(kind[op] == K_TAIL_CALL_METHOD){
				if(reenter(fr, fv, argv, recv))
					continue;
				return callv(g, rr, fv, recv, argv);
			}
			rv := callv(g, rr, fv, recv, argv);
			pushv(fr, rv);
		K_CALL0 or K_CALL1 or K_CALL2 or K_CALL3 or K_CALL =>
			argc: int;
			if(kind[op] == K_CALL)
				argc = op16(fr.f.code, fr.pc);
			else
				argc = kind[op] - K_CALL0;
			if(kind[op] == K_CALL)
				fr.pc += 2;
			argv := array[argc] of JsRead->V;
			for(i := argc - 1; i >= 0; i--)
				argv[i] = popv(fr);
			fv := popv(fr);
			pushv(fr, callv(g, rr, fv, mkundef(), argv));
		K_RETURN =>
			return popv(fr);
		K_RETURN_UNDEF =>
			return mkundef();
		K_NEG =>
			ov := popv(fr);
			if(ov.tag == JsRead->VBIG && ov.g != nil && ov.g.w != 0){
				ng := ref JsRead->Big;
				ng.w = 1;
				ng.neg = 1 - ov.g.neg;
				ng.nlimb = 2;
				ng.limbs = ov.g.limbs;
				nv: JsRead->V;
				nv.tag = JsRead->VBIG;
				nv.g = ng;
				pushv(fr, nv);
			}else if(ov.tag == JsRead->VBIG)
				pushv(fr, mkbig(-ov.bigv));
			else if(ov.tag == JsRead->VINT)
				pushv(fr, mkreal(-numval(ov)));
			else{
				ov = toprim(g, rr, ov, "number");
				pushv(fr, mkreal(-numval(ov)));
			}
		K_PLUS =>
			ov := toprim(g, rr, popv(fr), "number");
			pushv(fr, mkreal(numval(ov)));
		K_INSTANCEOF =>
			ct := popv(fr);
			av := popv(fr);
			yes := 0;
			if(ct.tag == VNATIVE){
				if(ct.b >= N_ERROR && ct.b <= N_URIERROR){
					cls := E_ERROR;
					if(ct.b == N_TYPEERROR)
						cls = E_TYPE;
					if(ct.b == N_RANGEERROR)
						cls = E_RANGE;
					if(ct.b == N_REFERROR)
						cls = E_REF;
					if(ct.b == N_SYNTAXERROR)
						cls = E_SYNTAX;
					if(ct.b == N_EVALERROR)
						cls = E_EVAL;
					if(ct.b == N_URIERROR)
						cls = E_URI;
					if(ct.b == N_ERROR)
						yes = av.tag == JsRead->VOBJ &&
							hasplain(av.o, "@@err");
					else
						yes = av.tag == JsRead->VOBJ &&
							av.o.etype == cls;
				}else if(ct.b == N_OBJECT_CTOR){
					yes = 0;
					if(av.tag == JsRead->VOBJ){
						cur := av.o.proto;
						if(cur == nil && av.o.nullproto == 0)
							yes = 1;
						for(k := 0; cur != nil && k < 32; k++){
							if(cur == objproto){
								yes = 1;
								break;
							}
							if(cur.proto == nil &&
							   cur.nullproto == 0){
								yes = 1;
								break;
							}
							cur = cur.proto;
						}
					}
				}
				else if(ct.b == N_ARRAY_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_LIST;
				else if(ct.b == N_FUNCTION)
					yes = av.tag == JsRead->VFUNC ||
						av.tag == VNATIVE ||
						(av.tag == JsRead->VOBJ &&
						 av.o.nkind == OK_BOUND);
				else if(ct.b >= N_TA_INT8 && ct.b <= N_TA_BIGUINT64)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_LIST &&
						av.o.takind == TA_INT8 + (ct.b - N_TA_INT8);
				else if(ct.b == N_SYMBOL)
					yes = av.tag == JsRead->VOBJ &&
						av.o.nkind == OK_SYMBOL;
				else if(ct.b == N_BIGINT_CTOR)
					yes = av.tag == JsRead->VBIG ||
						(av.tag == JsRead->VOBJ &&
						 av.o.nkind == OK_BOX &&
						 av.o.pval.tag == JsRead->VBIG);
				else if(ct.b == N_ABUF_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_ABUF &&
						av.o.tstr != "shared";
				else if(ct.b == N_SAB_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_ABUF &&
						av.o.tstr == "shared";
				else if(ct.b == N_TD_PDATE_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_PLAIN && av.o.cls == TD_PDATE;
				else if(ct.b == N_TD_PTIME_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_PLAIN && av.o.cls == TD_PTIME;
				else if(ct.b == N_TD_ZDT_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_PLAIN && av.o.cls == TD_ZDT;
				else if(ct.b == N_TD_PYM_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_PLAIN && av.o.cls == TD_PYM;
				else if(ct.b == N_TD_PMD_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_PLAIN && av.o.cls == TD_PMD;
				else if(ct.b == N_TD_PDT_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_PLAIN && av.o.cls == TD_DATETIME;
				else if(ct.b == N_TD_DURATION_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_PLAIN && av.o.cls == TD_DURATION;
				else if(ct.b == N_TD_INSTANT_CTOR)
					yes = av.tag == JsRead->VOBJ && av.o.nkind == OK_PLAIN && av.o.cls == TD_INSTANT;
				else if(av.tag == JsRead->VOBJ){
					tp := getprop(ct, "prototype");
					if(tp.tag == JsRead->VOBJ){
						cur := av.o.proto;
						for(k := 0; cur != nil && k < 32; k++){
							if(cur == tp.o){
								yes = 1;
								break;
							}
							cur = cur.proto;
						}
					}
				}
			}else if(ct.tag == JsRead->VOBJ &&
			   ct.o.nkind == OK_PROXY && av.tag == JsRead->VOBJ){
				tp := getprop(ct, "prototype");
				if(tp.tag != JsRead->VOBJ)
					typethrow("Function has non-object prototype in instanceof");
				cur := av.o.proto;
				for(k := 0; cur != nil && k < 64; k++){
					if(cur == tp.o){
						yes = 1;
						break;
					}
					cur = cur.proto;
				}
			}else if(ct.tag == JsRead->VFUNC && av.tag == JsRead->VOBJ){
				cv := getplain(av.o, "constructor");
				yes = veq(cv, ct);
				if(!yes){
					tp := getprop(ct, "prototype");
					po: ref JsRead->Obj;
					if(tp.tag == JsRead->VOBJ)
						po = tp.o;
					cur := av.o.proto;
					for(k := 0; cur != nil && k < 32; k++){
						if(cur == po){
							yes = 1;
							break;
						}
						cur = cur.proto;
					}
				}
			}
			pushv(fr, mkbool(yes));
		K_DUP =>
			pushv(fr, topv(fr));
		K_DUP1 =>
			b := fr.stk[fr.sp-1];
			a := fr.stk[fr.sp-2];
			fr.stk[fr.sp-2] = a;
			fr.stk[fr.sp-1] = a;
			fr.stk[fr.sp] = b;
			fr.sp++;
		K_DUP2 =>
			a := fr.stk[fr.sp-2];
			b := fr.stk[fr.sp-1];
			fr.stk[fr.sp] = a;
			fr.stk[fr.sp+1] = b;
			fr.sp += 2;
		K_DUP3 =>
			a := fr.stk[fr.sp-3];
			b := fr.stk[fr.sp-2];
			c := fr.stk[fr.sp-1];
			fr.stk[fr.sp] = a;
			fr.stk[fr.sp+1] = b;
			fr.stk[fr.sp+2] = c;
			fr.sp += 3;
		K_INSERT2 =>
			y := fr.stk[fr.sp-1];
			x := fr.stk[fr.sp-2];
			fr.stk[fr.sp-2] = y;
			fr.stk[fr.sp-1] = x;
			fr.stk[fr.sp] = y;
			fr.sp++;
		K_INSERT3 =>
			y := fr.stk[fr.sp-1];
			a := fr.stk[fr.sp-2];
			b := fr.stk[fr.sp-3];
			fr.stk[fr.sp-3] = y;
			fr.stk[fr.sp-2] = b;
			fr.stk[fr.sp-1] = a;
			fr.stk[fr.sp] = y;
			fr.sp++;
		K_INSERT4 =>
			y := fr.stk[fr.sp-1];
			a := fr.stk[fr.sp-2];
			b := fr.stk[fr.sp-3];
			c := fr.stk[fr.sp-4];
			fr.stk[fr.sp-4] = y;
			fr.stk[fr.sp-3] = c;
			fr.stk[fr.sp-2] = b;
			fr.stk[fr.sp-1] = a;
			fr.stk[fr.sp] = y;
			fr.sp++;
		K_PERM3 =>
			t := fr.stk[fr.sp-2];
			fr.stk[fr.sp-2] = fr.stk[fr.sp-3];
			fr.stk[fr.sp-3] = t;
		K_PERM4 =>
			t := fr.stk[fr.sp-2];
			fr.stk[fr.sp-2] = fr.stk[fr.sp-3];
			fr.stk[fr.sp-3] = fr.stk[fr.sp-4];
			fr.stk[fr.sp-4] = t;
		K_PERM5 =>
			t := fr.stk[fr.sp-2];
			fr.stk[fr.sp-2] = fr.stk[fr.sp-3];
			fr.stk[fr.sp-3] = fr.stk[fr.sp-4];
			fr.stk[fr.sp-4] = fr.stk[fr.sp-5];
			fr.stk[fr.sp-5] = t;
		K_SWAP =>
			t := fr.stk[fr.sp-2];
			fr.stk[fr.sp-2] = fr.stk[fr.sp-1];
			fr.stk[fr.sp-1] = t;
		K_DROP =>
			dv := popv(fr);
			if(dv.tag == JsRead->VOBJ && dv.o.nkind == OK_CATCH && fr.ncatch > 0)
				fr.ncatch--;
		* =>
			vmabort(sys->sprint("js: opcode %d at %d", op, fr.pc - 1));
		}
		}
	    }
	} exception e {
	"g:*" =>
		raise e;
	"a:*" =>
		raise e;
	"vm:*" =>
		raise e;
	* =>
		if(fr.ncatch == 0)
			raise e;
		fr.ncatch--;
		fr.sp = fr.catchsp[fr.ncatch] - 1;
		fr.pc = fr.catchpc[fr.ncatch];
		pushv(fr, throwval);
	}
}
printv(v: JsRead->V)
{
	if(v.tag == JsRead->VINT)
		sys->print("%d\n", v.b);
	else if(v.tag == JsRead->VREAL)
		sys->print("%g\n", v.r);
	else if(v.tag == JsRead->VSTR)
		sys->print("\"%s\"\n", v.s);
	else if(v.tag == JsRead->VBOOL){
		if(v.b)
			sys->print("true\n");
		else
			sys->print("false\n");
	}
	else
		sys->print("(value %d)\n", v.tag);
}

init(nil: ref Draw->Context, argv: list of string)
{
	sys = load Sys Sys->PATH;
	meta = load JsMeta JsMeta->PATH;
	jsread = load JsRead JsRead->PATH;
	if(meta == nil || jsread == nil){
		sys->print("jsvm: cannot load jsmeta/jsread: %r\n");
		return;
	}
	nativeprops = array[4096] of ref JsRead->Obj;
	rxkind = array[RX_MAX] of int;
	rxch = array[RX_MAX] of int;
	rxneg = array[RX_MAX] of int;
	rxset = array[RX_MAX] of string;
	rxoff = array[RX_MAX] of int;
	rxcnt = array[RX_MAX] of int;
	rxbounds = array[262144] of int;
	rxbn = 0;
	rxadv = 1;
	atomcache = array[GCMAX] of string;
	atomowner = array[GCMAX] of ref JsRead->R;
	gcaslot = array[GCMAX] of int;
	gcagen = array[GCMAX] of int;
	gggen = 1;
	rxmin = array[RX_MAX] of int;
	rxlazy = array[RX_MAX] of int;
	rxsave = array[64] of int;
	rxend = array[64] of int;
	rxgstack = array[64] of int;
	rxgnames = array[64] of string;
	rxraw = array[RX_MAX] of string;
	rxmax = array[RX_MAX] of int;
	natdel = array[4096] of int;
	natname = array[4096] of string;
	natlen = array[4096] of int;
	modspec = array[64] of string;
	modns = array[64] of JsRead->V;
	moderr = array[64] of JsRead->V;
	modloading = array[64] of int;
	moddefer = array[64] of int;
	moddone = array[64] of int;
	modmods = array[64] of ref JsRead->Mod;
	modn = 0;
	amblist = nil;
	for(ni := 0; ni < len natlen; ni++)
		natlen[ni] = -1;
	chn_year = array[] of {-25537, -25153, -24799, -24444, -24061, -23707, -23352, -22968, -22614, -22259, -21875, -21521, -21137, -20783, -20429, -20045, -19691, -19336, -18952, -18597, -18213, -17859, -17505, -17121, -16767, -16413, -16028, -15674, -15319, -14935, -14581, -14198, -13844, -13489, -13105, -12750, -12396, -12012, -11658, -11274, -10920, -10566, -10182, -9827, -9473, -9088, -8734, -8380, -7996, -7642, -7258, -6904, -6549, -6165, -5811, -5456, -5072, -4718, -4335, -3980, -3626, -3242, -2887, -2533, -2149, -1794, -1441, -1057, -702, -318, 36, 391, 775, 1129, 1483, 1867, 2221, 2605, 2959, 3314, 3698, 4053, 4407, 4791, 5145, 5529, 5883, 6237, 6621, 6976, 7331, 7715, 8069, 8423, 8806, 9161, 9545, 9899, 10254, 10638, 10992, 11346, 11730, 12084, 12439, 12823, 13177, 13562, 13916, 14270, 14654, 15008, 15362, 15746, 16101, 16485, 16839, 17194, 17578, 17932, 18286, 18670, 19024, 19379, 19763, 20117, 20501, 20855, 21209, 21593, 21948, 22302, 22686, 23041, 23425, 23779, 24133, 24517, 24871, 25225, 25609, 25964, 26319, 26703, 27057, 27441, 27795, 28149, 28533, 28887, 29242, 29626, 29981, 30365, 30719, 31073, 31456, 31811, 32165, 32549, 32904, 33258, 33642, 33996, 34380, 34734, 35089, 35473, 35827, 36182, 36566, 36920, 37304, 37658, 38012, 38396, 38751, 39105, 39489, 39844, 40198, 40582, 40936, 41320, 41674, 42029, 42413, 42767, 43122, 43505, 43859, 44243, 44597, 44952, 45336, 45691, 46045, 46429, 46783};
	chn_leap = array[] of {8, 0, 0, 5, 0, 0, 4, 0, 0, 2, 0, 6, 0, 0, 5, 0, 0, 2, 0, 7, 0, 0, 5, 0, 0, 4, 0, 0, 2, 0, 6, 0, 0, 5, 0, 0, 3, 0, 7, 0, 0, 6, 0, 0, 4, 0, 0, 2, 0, 7, 0, 0, 5, 0, 0, 3, 0, 8, 0, 0, 6, 0, 0, 4, 0, 0, 3, 0, 7, 0, 0, 5, 0, 0, 4, 0, 8, 0, 0, 6, 0, 0, 4, 0, 10, 0, 0, 6, 0, 0, 5, 0, 0, 3, 0, 8, 0, 0, 5, 0, 0, 4, 0, 0, 2, 0, 7, 0, 0, 5, 0, 0, 4, 0, 9, 0, 0, 6, 0, 0, 4, 0, 0, 2, 0, 6, 0, 0, 5, 0, 0, 3, 0, 11, 0, 0, 6, 0, 0, 5, 0, 0, 2, 0, 7, 0, 0, 5, 0, 0, 3, 0, 8, 0, 0, 6, 0, 0, 4, 0, 0, 3, 0, 7, 0, 0, 5, 0, 0, 4, 0, 8, 0, 0, 6, 0, 0, 4, 0, 0, 3, 0, 7, 0, 0, 5, 0, 0, 4, 0, 8, 0, 0, 6, 0, 0, 4, 0, 0};
	chn_len = array[] of {29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 0, 30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 0, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 0, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 0, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 0, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 0, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 0, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 30, 0, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 0, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 0, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 0, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 0, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 0, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 0, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 0, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 0, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 0, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 0, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 0, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 0, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 0, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 0, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 30, 0, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 0, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 0, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 30, 29, 29, 0, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 0, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 0, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 0, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 0, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 0, 30, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 0, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 29, 0, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 0, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 30, 0, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 0, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 0, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 0, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 0, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 0, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 0, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 0, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 0, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 0, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 0, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 0, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 0, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 30, 29, 0, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 0, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 0, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 0, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 0, 30, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 0, 29, 30, 30, 30, 29, 29, 30, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 29, 30, 30, 29, 30, 29, 29, 29, 30, 29, 30, 30, 29, 0, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 0, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 0, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 29, 30, 30, 29, 30, 29, 29, 29, 30, 29, 30, 30, 29, 30, 0, 30, 30, 29, 30, 29, 29, 29, 30, 29, 30, 29, 30, 0};
	dan_year = array[] of {-25537, -25153, -24799, -24444, -24061, -23707, -23352, -22968, -22614, -22259, -21875, -21521, -21137, -20783, -20429, -20045, -19690, -19336, -18952, -18597, -18213, -17859, -17505, -17121, -16767, -16413, -16028, -15674, -15319, -14935, -14581, -14198, -13844, -13489, -13105, -12750, -12396, -12012, -11658, -11274, -10920, -10566, -10182, -9827, -9472, -9088, -8734, -8380, -7996, -7642, -7258, -6904, -6549, -6165, -5810, -5456, -5072, -4718, -4334, -3980, -3626, -3242, -2887, -2533, -2149, -1794, -1440, -1057, -702, -318, 36, 391, 775, 1129, 1483, 1867, 2221, 2605, 2959, 3314, 3698, 4053, 4407, 4791, 5145, 5529, 5883, 6237, 6622, 6976, 7331, 7715, 8069, 8423, 8806, 9161, 9545, 9900, 10254, 10638, 10992, 11346, 11730, 12084, 12439, 12823, 13177, 13562, 13916, 14270, 14654, 15008, 15362, 15746, 16101, 16485, 16839, 17194, 17578, 17932, 18286, 18670, 19024, 19379, 19763, 20117, 20501, 20856, 21210, 21593, 21948, 22302, 22686, 23041, 23425, 23779, 24133, 24517, 24871, 25225, 25609, 25964, 26319, 26703, 27057, 27441, 27795, 28149, 28533, 28887};
	dan_leap = array[] of {8, 0, 0, 5, 0, 0, 4, 0, 0, 2, 0, 6, 0, 0, 5, 0, 0, 2, 0, 7, 0, 0, 5, 0, 0, 4, 0, 0, 2, 0, 6, 0, 0, 5, 0, 0, 3, 0, 7, 0, 0, 6, 0, 0, 4, 0, 0, 2, 0, 7, 0, 0, 5, 0, 0, 3, 0, 8, 0, 0, 6, 0, 0, 4, 0, 0, 3, 0, 7, 0, 0, 5, 0, 0, 4, 0, 8, 0, 0, 6, 0, 0, 4, 0, 10, 0, 0, 6, 0, 0, 5, 0, 0, 3, 0, 8, 0, 0, 5, 0, 0, 4, 0, 0, 2, 0, 7, 0, 0, 5, 0, 0, 3, 0, 9, 0, 0, 5, 0, 0, 4, 0, 0, 2, 0, 6, 0, 0, 5, 0, 0, 3, 0, 11, 0, 0, 6, 0, 0, 5, 0, 0, 2, 0, 7, 0, 0, 5, 0, 0};
	dan_len = array[] of {29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 0, 30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 0, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 0, 30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 0, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 0, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 0, 30, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 0, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 0, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 0, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 0, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 0, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 0, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 0, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 0, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 30, 0, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 0, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 0, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 0, 29, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 29, 0, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 0, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 0, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 0, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 0, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 0, 30, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 0, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 0, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 0, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 0, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 0, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 0, 30, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 0, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 29, 0, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 0, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 0, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 0, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 0, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 0, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 0, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 0, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 0, 29, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 30, 0, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 0, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 0, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 0, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 0, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 0, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 0, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 0, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 0, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 0, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 0, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 0};

	meta->init();
	daytime = load Daytime Daytime->PATH;
	mt = load Math Math->PATH;
	initkind();

	argv = tl argv;
	while(argv != nil){
		if(hd argv == "-t"){
			trace = 1;
			argv = tl argv;
		}else if(hd argv == "-q"){
			quiet = 1;
			argv = tl argv;
		}else if(hd argv == "-m"){
			argv = tl argv;
			if(argv != nil){
				moddir = hd argv;
				argv = tl argv;
			}
		}else
			break;
	}
	if(argv == nil){
		sys->print("usage: jsvm file.bc [dom-address]\n");
		return;
	}
	bcf := hd argv;
	argv = tl argv;
	domaddr := "";
	if(argv != nil){
		domaddr = hd argv;
		argv = tl argv;
		if(domaddr == "-")
			domaddr = "";
	}
	(data, err) := readfile(bcf);
	if(err != ""){
		sys->print("jsvm: %s: %s\n", bcf, err);
		return;
	}
	(rr, rerr) := jsread->read(data);
	if(rerr != ""){
		sys->print("jsvm: %s\n", rerr);
		return;
	}
	curg = nil;
	currr = rr;
	root := rr.root;
if(root.tag == JsRead->VMOD && root.m != nil && root.m.func != nil){
		rootm = root.m;
		modv: JsRead->V;
		modv.tag = JsRead->VFUNC;
		modv.f = root.m.func;
		root = modv;
	}
if(root.tag != JsRead->VFUNC){
		sys->print("jsvm: not a function (tag %d)\n", root.tag);
		return;
	}

	g := ref G;
	g.names = array[64] of string;
	g.vals = array[64] of JsRead->V;
	curg = g;
	setg(g, "setTimeout", mknative(N_TIMER));
	setg(g, "print", mknative(N_PRINT));
	setg(g, "String", mknative(N_STRING));
	setg(g, "Boolean", mknative(N_BOOLEAN));
	setg(g, "Function", mknative(N_FUNCTION));
	setg(g, "Map", mknative(N_MAP_CTOR));
	tdpro = array[9] of ref JsRead->Obj;
	for(ti := 0; ti < 9; ti++){
		tp := ref JsRead->Obj;
		tp.nkind = OK_PLAIN;
		tdpro[ti] = tp;
	}
	setplain(tdpro[TD_PDATE], "constructor", mknative(N_TD_PDATE_CTOR));
	setplain(tdpro[TD_PDATE], "toString", mkn(N_TD_TOSTRING, "toString"));
	setplain(tdpro[TD_PDATE], "toJSON", mkn(N_TD_TOJSON, "toJSON"));
	setplain(tdpro[TD_PDATE], "withCalendar", mkn(N_TD_WITHCAL, "withCalendar"));
	setplain(tdpro[TD_PDATE], "toLocaleString", mkn(N_TD_TOLOCALE, "toLocaleString"));
	setplain(tdpro[TD_PDATE], "equals", mkn(N_TD_EQUALS, "equals"));
	setplain(tdpro[TD_PDATE], "valueOf", mkn(N_TD_VALUEOF, "valueOf"));
	setplain(tdpro[TD_PDATE], "getISOFields", mkn(N_TD_GETISOFIELDS, "getISOFields"));
	setplain(tdpro[TD_PDATE], "add", mkn(N_TD_PDATE_ADD, "add"));
	setplain(tdpro[TD_PDATE], "subtract", mkn(N_TD_PDATE_SUB, "subtract"));
	setplain(tdpro[TD_PDATE], "with", mkn(N_TD_PDATE_WITH, "with"));
	setplain(tdpro[TD_PDATE], "until", mkn(N_TD_PDATE_UNTIL, "until"));
	setplain(tdpro[TD_PDATE], "since", mkn(N_TD_PDATE_SINCE, "since"));
	setplain(tdpro[TD_PDATE], "toPlainDateTime", mkn(N_TD_PDATE_TOPDT, "toPlainDateTime"));
	setplain(tdpro[TD_PDATE], "toZonedDateTime", mkn(N_TD_PDATE_TOZDT, "toZonedDateTime"));
	setplain(tdpro[TD_PDATE], "toPlainYearMonth", mkn(N_TD_PDATE_TOPYM, "toPlainYearMonth"));
	setplain(tdpro[TD_PDATE], "toPlainMonthDay", mkn(N_TD_PDATE_TOPMD, "toPlainMonthDay"));
	setplain(tdpro[TD_PTIME], "constructor", mknative(N_TD_PTIME_CTOR));
	setplain(tdpro[TD_PTIME], "toString", mkn(N_TD_TOSTRING, "toString"));
	setplain(tdpro[TD_PTIME], "toJSON", mkn(N_TD_TOJSON, "toJSON"));
	setplain(tdpro[TD_PTIME], "toLocaleString", mkn(N_TD_TOLOCALE, "toLocaleString"));
	setplain(tdpro[TD_PTIME], "equals", mkn(N_TD_EQUALS, "equals"));
	setplain(tdpro[TD_PTIME], "valueOf", mkn(N_TD_VALUEOF, "valueOf"));
	setplain(tdpro[TD_PTIME], "getISOFields", mkn(N_TD_GETISOFIELDS, "getISOFields"));
	setplain(tdpro[TD_PTIME], "add", mkn(N_TD_PTIME_ADD, "add"));
	setplain(tdpro[TD_PTIME], "subtract", mkn(N_TD_PTIME_SUB, "subtract"));
	setplain(tdpro[TD_PTIME], "with", mkn(N_TD_PTIME_WITH, "with"));
	setplain(tdpro[TD_PTIME], "until", mkn(N_TD_PTIME_UNTIL, "until"));
	setplain(tdpro[TD_PTIME], "since", mkn(N_TD_PTIME_SINCE, "since"));
	setplain(tdpro[TD_PTIME], "toPlainDateTime", mkn(N_TD_PTIME_TOPDT, "toPlainDateTime"));
	setplain(tdpro[TD_PTIME], "round", mkn(N_TD_PTIME_ROUND, "round"));
	setplain(tdpro[TD_ZDT], "constructor", mknative(N_TD_ZDT_CTOR));
	setplain(tdpro[TD_ZDT], "toString", mkn(N_TD_TOSTRING, "toString"));
	setplain(tdpro[TD_ZDT], "toJSON", mkn(N_TD_TOJSON, "toJSON"));
	setplain(tdpro[TD_ZDT], "withCalendar", mkn(N_TD_WITHCAL, "withCalendar"));
	setplain(tdpro[TD_ZDT], "toLocaleString", mkn(N_TD_TOLOCALE, "toLocaleString"));
	setplain(tdpro[TD_ZDT], "equals", mkn(N_TD_EQUALS, "equals"));
	setplain(tdpro[TD_ZDT], "valueOf", mkn(N_TD_VALUEOF, "valueOf"));
	setplain(tdpro[TD_ZDT], "add", mkn(N_TD_ZDT_ADD, "add"));
	setplain(tdpro[TD_ZDT], "subtract", mkn(N_TD_ZDT_SUB, "subtract"));
	setplain(tdpro[TD_ZDT], "with", mkn(N_TD_ZDT_WITH, "with"));
	setplain(tdpro[TD_ZDT], "toInstant", mkn(N_TD_ZDT_TOINST, "toInstant"));
	setplain(tdpro[TD_ZDT], "toPlainDate", mkn(N_TD_ZDT_TODATE, "toPlainDate"));
	setplain(tdpro[TD_ZDT], "toPlainTime", mkn(N_TD_ZDT_TOTIME, "toPlainTime"));
	setplain(tdpro[TD_ZDT], "toPlainDateTime", mkn(N_TD_ZDT_TOPDT, "toPlainDateTime"));
	setplain(tdpro[TD_ZDT], "round", mkn(N_TD_ZDT_ROUND, "round"));
	setplain(tdpro[TD_ZDT], "withPlainTime", mkn(N_TD_ZDT_WITHPT, "withPlainTime"));
	setplain(tdpro[TD_ZDT], "withTimeZone", mkn(N_TD_ZDT_WITHTZ, "withTimeZone"));
	setplain(tdpro[TD_ZDT], "startOfDay", mkn(N_TD_ZDT_STARTOFDAY, "startOfDay"));
	setplain(tdpro[TD_ZDT], "getTimeZoneTransition", mkn(N_TD_ZDT_GETTZTRANS, "getTimeZoneTransition"));
	setplain(tdpro[TD_PYM], "constructor", mknative(N_TD_PYM_CTOR));
	setplain(tdpro[TD_PYM], "toString", mkn(N_TD_TOSTRING, "toString"));
	setplain(tdpro[TD_PYM], "toJSON", mkn(N_TD_TOJSON, "toJSON"));
	setplain(tdpro[TD_PYM], "withCalendar", mkn(N_TD_WITHCAL, "withCalendar"));
	setplain(tdpro[TD_PYM], "toLocaleString", mkn(N_TD_TOLOCALE, "toLocaleString"));
	setplain(tdpro[TD_PYM], "equals", mkn(N_TD_EQUALS, "equals"));
	setplain(tdpro[TD_PYM], "valueOf", mkn(N_TD_VALUEOF, "valueOf"));
	setplain(tdpro[TD_PYM], "add", mkn(N_TD_PYM_ADD, "add"));
	setplain(tdpro[TD_PYM], "subtract", mkn(N_TD_PYM_SUB, "subtract"));
	setplain(tdpro[TD_PYM], "with", mkn(N_TD_PYM_WITH, "with"));
	setplain(tdpro[TD_PYM], "until", mkn(N_TD_PYM_UNTIL, "until"));
	setplain(tdpro[TD_PYM], "since", mkn(N_TD_PYM_SINCE, "since"));
	setplain(tdpro[TD_PYM], "toPlainDate", mkn(N_TD_PYM_TODATE, "toPlainDate"));
	setplain(tdpro[TD_PMD], "constructor", mknative(N_TD_PMD_CTOR));
	setplain(tdpro[TD_PMD], "toString", mkn(N_TD_TOSTRING, "toString"));
	setplain(tdpro[TD_PMD], "toJSON", mkn(N_TD_TOJSON, "toJSON"));
	setplain(tdpro[TD_PMD], "withCalendar", mkn(N_TD_WITHCAL, "withCalendar"));
	setplain(tdpro[TD_PMD], "toLocaleString", mkn(N_TD_TOLOCALE, "toLocaleString"));
	setplain(tdpro[TD_PMD], "equals", mkn(N_TD_EQUALS, "equals"));
	setplain(tdpro[TD_PMD], "valueOf", mkn(N_TD_VALUEOF, "valueOf"));
	setplain(tdpro[TD_PMD], "with", mkn(N_TD_PMD_WITH, "with"));
	setplain(tdpro[TD_PMD], "toPlainDate", mkn(N_TD_PMD_TODATE, "toPlainDate"));
	setplain(tdpro[TD_DATETIME], "constructor", mknative(N_TD_PDT_CTOR));
	setplain(tdpro[TD_DATETIME], "toString", mkn(N_TD_TOSTRING, "toString"));
	setplain(tdpro[TD_DATETIME], "toJSON", mkn(N_TD_TOJSON, "toJSON"));
	setplain(tdpro[TD_DATETIME], "withCalendar", mkn(N_TD_WITHCAL, "withCalendar"));
	setplain(tdpro[TD_DATETIME], "toLocaleString", mkn(N_TD_TOLOCALE, "toLocaleString"));
	setplain(tdpro[TD_DATETIME], "equals", mkn(N_TD_EQUALS, "equals"));
	setplain(tdpro[TD_DATETIME], "valueOf", mkn(N_TD_VALUEOF, "valueOf"));
	setplain(tdpro[TD_DATETIME], "getISOFields", mkn(N_TD_GETISOFIELDS, "getISOFields"));
	setplain(tdpro[TD_DATETIME], "add", mkn(N_TD_PDT_ADD, "add"));
	setplain(tdpro[TD_DATETIME], "subtract", mkn(N_TD_PDT_SUB, "subtract"));
	setplain(tdpro[TD_DATETIME], "with", mkn(N_TD_PDT_WITH, "with"));
	setplain(tdpro[TD_DATETIME], "until", mkn(N_TD_PDT_UNTIL, "until"));
	setplain(tdpro[TD_DATETIME], "since", mkn(N_TD_PDT_SINCE, "since"));
	setplain(tdpro[TD_DATETIME], "toPlainDate", mkn(N_TD_PDT_TODATE, "toPlainDate"));
	setplain(tdpro[TD_DATETIME], "toPlainTime", mkn(N_TD_PDT_TOTIME, "toPlainTime"));
	setplain(tdpro[TD_DATETIME], "toZonedDateTime", mkn(N_TD_PDT_TOZDT, "toZonedDateTime"));
	setplain(tdpro[TD_DATETIME], "round", mkn(N_TD_PDT_ROUND, "round"));
	setplain(tdpro[TD_DATETIME], "withPlainTime", mkn(N_TD_PDT_WITHPT, "withPlainTime"));
	setplain(tdpro[TD_DURATION], "constructor", mknative(N_TD_DURATION_CTOR));
	setplain(tdpro[TD_DURATION], "toString", mkn(N_TD_TOSTRING, "toString"));
	setplain(tdpro[TD_DURATION], "toJSON", mkn(N_TD_TOJSON, "toJSON"));
	setplain(tdpro[TD_DURATION], "toLocaleString", mkn(N_TD_TOLOCALE, "toLocaleString"));
	setplain(tdpro[TD_DURATION], "equals", mkn(N_TD_EQUALS, "equals"));
	setplain(tdpro[TD_DURATION], "valueOf", mkn(N_TD_VALUEOF, "valueOf"));
	setplain(tdpro[TD_DURATION], "negated", mkn(N_TD_DUR_NEGATED, "negated"));
	setplain(tdpro[TD_DURATION], "abs", mkn(N_TD_DUR_ABS, "abs"));
	setplain(tdpro[TD_DURATION], "with", mkn(N_TD_DUR_WITH, "with"));
	setplain(tdpro[TD_DURATION], "round", mkn(N_TD_DUR_ROUND, "round"));
	setplain(tdpro[TD_DURATION], "total", mkn(N_TD_DUR_TOTAL, "total"));
	setplain(tdpro[TD_DURATION], "add", mkn(N_TD_DUR_ADD, "add"));
	setplain(tdpro[TD_DURATION], "subtract", mkn(N_TD_DUR_SUB, "subtract"));
	setplain(tdpro[TD_INSTANT], "constructor", mknative(N_TD_INSTANT_CTOR));
	setplain(tdpro[TD_INSTANT], "toString", mkn(N_TD_TOSTRING, "toString"));
	setplain(tdpro[TD_INSTANT], "toJSON", mkn(N_TD_TOJSON, "toJSON"));
	setplain(tdpro[TD_INSTANT], "toLocaleString", mkn(N_TD_TOLOCALE, "toLocaleString"));
	setplain(tdpro[TD_INSTANT], "equals", mkn(N_TD_EQUALS, "equals"));
	setplain(tdpro[TD_INSTANT], "valueOf", mkn(N_TD_VALUEOF, "valueOf"));
	setplain(tdpro[TD_INSTANT], "add", mkn(N_TD_INST_ADD, "add"));
	setplain(tdpro[TD_INSTANT], "subtract", mkn(N_TD_INST_SUB, "subtract"));
	setplain(tdpro[TD_INSTANT], "until", mkn(N_TD_INST_UNTIL, "until"));
	setplain(tdpro[TD_INSTANT], "since", mkn(N_TD_INST_SINCE, "since"));
	setplain(tdpro[TD_INSTANT], "round", mkn(N_TD_INST_ROUND, "round"));
	tns := ref JsRead->Obj;
	tns.nkind = OK_PLAIN;
	setplain(tns, "PlainDate", mkn(N_TD_PDATE_CTOR, "PlainDate"));
	setplain(tns, "PlainTime", mkn(N_TD_PTIME_CTOR, "PlainTime"));
	setplain(tns, "Duration", mkn(N_TD_DURATION_CTOR, "Duration"));
	setplain(tns, "Instant", mkn(N_TD_INSTANT_CTOR, "Instant"));
	setplain(tns, "PlainDateTime", mkn(N_TD_PDT_CTOR, "PlainDateTime"));
	setplain(tns, "PlainYearMonth", mkn(N_TD_PYM_CTOR, "PlainYearMonth"));
	setplain(tns, "PlainMonthDay", mkn(N_TD_PMD_CTOR, "PlainMonthDay"));
	setplain(tns, "ZonedDateTime", mkn(N_TD_ZDT_CTOR, "ZonedDateTime"));
	tnow := ref JsRead->Obj;
	tnow.nkind = OK_PLAIN;
	setplain(tnow, "instant", mkn(N_TD_NOW_INSTANT, "instant"));
	setplain(tnow, "plainDateISO", mkn(N_TD_NOW_PDATE, "plainDateISO"));
	setplain(tnow, "plainDateTimeISO", mkn(N_TD_NOW_PDT, "plainDateTimeISO"));
	setplain(tnow, "plainTimeISO", mkn(N_TD_NOW_PTIME, "plainTimeISO"));
	setplain(tnow, "timeZoneId", mkn(N_TD_NOW_TZID, "timeZoneId"));
	setplain(tnow, "zonedDateTimeISO", mkn(N_TD_NOW_ZDT, "zonedDateTimeISO"));
	tnowm := array[] of {"instant", "plainDateISO", "plainDateTimeISO",
		"plainTimeISO", "timeZoneId", "zonedDateTimeISO"};
	for(tnmi := 0; tnmi < len tnowm; tnmi++)
		pfset(tnow, tnowm[tnmi], P_NONENUM, 1);
	setplain(tns, "Now", mkobj(tnow));
	tdacc(tdpro[TD_PDATE], "year", N_TD_G_YEAR);
	tdacc(tdpro[TD_PDATE], "month", N_TD_G_MONTH);
	tdacc(tdpro[TD_PDATE], "monthCode", N_TD_G_MONTHCODE);
	tdacc(tdpro[TD_PDATE], "day", N_TD_G_DAY);
	tdacc(tdpro[TD_PDATE], "dayOfWeek", N_TD_G_DAYOFWEEK);
	tdacc(tdpro[TD_PDATE], "daysInWeek", N_TD_G_DAYSINWEEK);
	tdacc(tdpro[TD_PDATE], "yearOfWeek", N_TD_G_YEAROFWEEK);
	tdacc(tdpro[TD_PDATE], "dayOfYear", N_TD_G_DAYOFYEAR);
	tdacc(tdpro[TD_PDATE], "weekOfYear", N_TD_G_WEEKOFYEAR);
	tdacc(tdpro[TD_PDATE], "daysInMonth", N_TD_G_DAYSINMONTH);
	tdacc(tdpro[TD_PDATE], "daysInYear", N_TD_G_DAYSINYEAR);
	tdacc(tdpro[TD_PDATE], "inLeapYear", N_TD_G_INLEAPYEAR);
	tdacc(tdpro[TD_PDATE], "era", N_TD_G_ERA);
	tdacc(tdpro[TD_PDATE], "eraYear", N_TD_G_ERAYEAR);
	tdacc(tdpro[TD_PDATE], "calendarId", N_TD_G_CALENDARID);
	tdacc(tdpro[TD_PDATE], "monthsInYear", N_TD_G_MONTHSINYEAR);
	tdacc(tdpro[TD_ZDT], "year", N_TD_G_YEAR);
	tdacc(tdpro[TD_ZDT], "month", N_TD_G_MONTH);
	tdacc(tdpro[TD_ZDT], "monthCode", N_TD_G_MONTHCODE);
	tdacc(tdpro[TD_ZDT], "day", N_TD_G_DAY);
	tdacc(tdpro[TD_ZDT], "dayOfWeek", N_TD_G_DAYOFWEEK);
	tdacc(tdpro[TD_ZDT], "dayOfYear", N_TD_G_DAYOFYEAR);
	tdacc(tdpro[TD_ZDT], "weekOfYear", N_TD_G_WEEKOFYEAR);
	tdacc(tdpro[TD_ZDT], "daysInMonth", N_TD_G_DAYSINMONTH);
	tdacc(tdpro[TD_ZDT], "daysInYear", N_TD_G_DAYSINYEAR);
	tdacc(tdpro[TD_ZDT], "inLeapYear", N_TD_G_INLEAPYEAR);
	tdacc(tdpro[TD_ZDT], "monthsInYear", N_TD_G_MONTHSINYEAR);
	tdacc(tdpro[TD_ZDT], "calendarId", N_TD_G_CALENDARID);
	tdacc(tdpro[TD_ZDT], "era", N_TD_G_ERA);
	tdacc(tdpro[TD_ZDT], "eraYear", N_TD_G_ERAYEAR);
	tdacc(tdpro[TD_ZDT], "daysInWeek", N_TD_G_DAYSINWEEK);
	tdacc(tdpro[TD_ZDT], "yearOfWeek", N_TD_G_YEAROFWEEK);
	tdacc(tdpro[TD_ZDT], "hour", N_TD_G_HOUR);
	tdacc(tdpro[TD_ZDT], "minute", N_TD_G_MINUTE);
	tdacc(tdpro[TD_ZDT], "second", N_TD_G_SECOND);
	tdacc(tdpro[TD_ZDT], "millisecond", N_TD_G_MS);
	tdacc(tdpro[TD_ZDT], "microsecond", N_TD_G_US);
	tdacc(tdpro[TD_ZDT], "nanosecond", N_TD_G_NS);
	tdacc(tdpro[TD_ZDT], "epochMilliseconds", N_TD_G_EPOCHMS);
	tdacc(tdpro[TD_ZDT], "epochNanoseconds", N_TD_G_EPOCHNS);
	tdacc(tdpro[TD_ZDT], "timeZoneId", N_TD_G_TIMEZONEID);
	tdacc(tdpro[TD_ZDT], "offsetNanoseconds", N_TD_G_OFFSETNS);
	tdacc(tdpro[TD_ZDT], "offset", N_TD_G_OFFSET);
	tdacc(tdpro[TD_ZDT], "hoursInDay", N_TD_G_HOURSINDAY);
	tdacc(tdpro[TD_PYM], "year", N_TD_G_YEAR);
	tdacc(tdpro[TD_PYM], "month", N_TD_G_MONTH);
	tdacc(tdpro[TD_PYM], "monthCode", N_TD_G_MONTHCODE);
	tdacc(tdpro[TD_PYM], "daysInMonth", N_TD_G_DAYSINMONTH);
	tdacc(tdpro[TD_PYM], "daysInYear", N_TD_G_DAYSINYEAR);
	tdacc(tdpro[TD_PYM], "inLeapYear", N_TD_G_INLEAPYEAR);
	tdacc(tdpro[TD_PYM], "monthsInYear", N_TD_G_MONTHSINYEAR);
	tdacc(tdpro[TD_PYM], "era", N_TD_G_ERA);
	tdacc(tdpro[TD_PYM], "eraYear", N_TD_G_ERAYEAR);
	tdacc(tdpro[TD_PYM], "calendarId", N_TD_G_CALENDARID);
	tdacc(tdpro[TD_PMD], "monthCode", N_TD_G_MONTHCODE);
	tdacc(tdpro[TD_PMD], "day", N_TD_G_DAY);
	tdacc(tdpro[TD_PMD], "calendarId", N_TD_G_CALENDARID);
	tdacc(tdpro[TD_DATETIME], "year", N_TD_G_YEAR);
	tdacc(tdpro[TD_DATETIME], "month", N_TD_G_MONTH);
	tdacc(tdpro[TD_DATETIME], "monthCode", N_TD_G_MONTHCODE);
	tdacc(tdpro[TD_DATETIME], "day", N_TD_G_DAY);
	tdacc(tdpro[TD_DATETIME], "dayOfWeek", N_TD_G_DAYOFWEEK);
	tdacc(tdpro[TD_DATETIME], "dayOfYear", N_TD_G_DAYOFYEAR);
	tdacc(tdpro[TD_DATETIME], "weekOfYear", N_TD_G_WEEKOFYEAR);
	tdacc(tdpro[TD_DATETIME], "daysInMonth", N_TD_G_DAYSINMONTH);
	tdacc(tdpro[TD_DATETIME], "daysInYear", N_TD_G_DAYSINYEAR);
	tdacc(tdpro[TD_DATETIME], "inLeapYear", N_TD_G_INLEAPYEAR);
	tdacc(tdpro[TD_DATETIME], "era", N_TD_G_ERA);
	tdacc(tdpro[TD_DATETIME], "eraYear", N_TD_G_ERAYEAR);
	tdacc(tdpro[TD_DATETIME], "calendarId", N_TD_G_CALENDARID);
	tdacc(tdpro[TD_DATETIME], "monthsInYear", N_TD_G_MONTHSINYEAR);
	tdacc(tdpro[TD_DATETIME], "daysInWeek", N_TD_G_DAYSINWEEK);
	tdacc(tdpro[TD_DATETIME], "yearOfWeek", N_TD_G_YEAROFWEEK);
	tdacc(tdpro[TD_DATETIME], "hour", N_TD_G_HOUR);
	tdacc(tdpro[TD_DATETIME], "minute", N_TD_G_MINUTE);
	tdacc(tdpro[TD_DATETIME], "second", N_TD_G_SECOND);
	tdacc(tdpro[TD_DATETIME], "millisecond", N_TD_G_MS);
	tdacc(tdpro[TD_DATETIME], "microsecond", N_TD_G_US);
	tdacc(tdpro[TD_DATETIME], "nanosecond", N_TD_G_NS);
	tdacc(tdpro[TD_PTIME], "hour", N_TD_G_HOUR);
	tdacc(tdpro[TD_PTIME], "minute", N_TD_G_MINUTE);
	tdacc(tdpro[TD_PTIME], "second", N_TD_G_SECOND);
	tdacc(tdpro[TD_PTIME], "millisecond", N_TD_G_MS);
	tdacc(tdpro[TD_PTIME], "microsecond", N_TD_G_US);
	tdacc(tdpro[TD_PTIME], "nanosecond", N_TD_G_NS);
	tdacc(tdpro[TD_DURATION], "years", N_TD_G_YEARS);
	tdacc(tdpro[TD_DURATION], "months", N_TD_G_MONTHS);
	tdacc(tdpro[TD_DURATION], "weeks", N_TD_G_WEEKS);
	tdacc(tdpro[TD_DURATION], "days", N_TD_G_DAYS);
	tdacc(tdpro[TD_DURATION], "hours", N_TD_G_HOURS);
	tdacc(tdpro[TD_DURATION], "minutes", N_TD_G_MINUTES);
	tdacc(tdpro[TD_DURATION], "seconds", N_TD_G_SECONDS);
	tdacc(tdpro[TD_DURATION], "milliseconds", N_TD_G_MILLISECONDS);
	tdacc(tdpro[TD_DURATION], "microseconds", N_TD_G_MICROSECONDS);
	tdacc(tdpro[TD_DURATION], "nanoseconds", N_TD_G_NANOSECONDS);
	tdacc(tdpro[TD_DURATION], "sign", N_TD_G_SIGN);
	tdacc(tdpro[TD_DURATION], "blank", N_TD_G_BLANK);
	tdacc(tdpro[TD_INSTANT], "epochMilliseconds", N_TD_G_EPOCHMS);
	tdacc(tdpro[TD_INSTANT], "epochNanoseconds", N_TD_G_EPOCHNS);
	natlen[N_TD_COMPARE] = 2;
	natlen[N_TD_TOLOCALE] = 0;
	natlen[N_TD_PDATE_TOPDT] = 0;
	natlen[N_TD_PDATE_TOPYM] = 0;
	natlen[N_TD_PDATE_TOPMD] = 0;
	natlen[N_TD_PDT_TODATE] = 0;
	natlen[N_TD_PDT_TOTIME] = 0;
	natlen[N_TD_ZDT_TOINST] = 0;
	natlen[N_TD_ZDT_TODATE] = 0;
	natlen[N_TD_ZDT_TOTIME] = 0;
	natlen[N_TD_ZDT_TOPDT] = 0;
	natlen[N_TD_ZDT_STARTOFDAY] = 0;
	natlen[N_TD_PDT_WITHPT] = 0;
	natlen[N_TD_ZDT_WITHPT] = 0;
	natlen[N_TD_ZDT_GETTZTRANS] = 1;
	natlen[N_FUNC_HASINSTANCE] = 1;
	natlen[N_MATH_RANDOM] = 0;
	natlen[N_TD_PDATE_WITH] = 1;
	natlen[N_TD_PTIME_WITH] = 1;
	natlen[N_TD_PDT_WITH] = 1;
	natlen[N_TD_PYM_WITH] = 1;
	natlen[N_TD_PMD_WITH] = 1;
	natlen[N_TD_ZDT_WITH] = 1;
	natlen[N_TD_PYM_TODATE] = 1;
	natlen[N_TD_PMD_TODATE] = 1;
	for(tii := N_TA_INT8; tii <= N_TA_BIGUINT64; tii++)
		natlen[tii] = 3;
	natlen[N_ATOMICS_ADD] = 3;
	natlen[N_ATOMICS_SUB] = 3;
	natlen[N_ATOMICS_AND] = 3;
	natlen[N_ATOMICS_OR] = 3;
	natlen[N_ATOMICS_XOR] = 3;
	natlen[N_ATOMICS_EXCHANGE] = 3;
	natlen[N_ATOMICS_CMPXCHG] = 4;
	natlen[N_ATOMICS_LOAD] = 2;
	natlen[N_ATOMICS_STORE] = 3;
	natlen[N_ATOMICS_WAIT] = 4;
	natlen[N_ATOMICS_NOTIFY] = 3;
	natlen[N_ATOMICS_WAITASYNC] = 4;
	natlen[N_ATOMICS_PAUSE] = 0;
	natlen[N_DATE_PARSE] = 1;
	natlen[N_TA_SET] = 1;
	natlen[N_TA_SUBARRAY] = 2;
	natlen[N_BIGINT_TOSTRING] = 0;
	natlen[N_NUM_ISINTEGER] = 1;
	natlen[N_NUM_ISSAFE] = 1;
	natlen[N_MATH_F16ROUND] = 1;
	natlen[N_DATE_TOTEMPORALINSTANT] = 0;
	natlen[N_OBJ_GROUPBY] = 2;
	natlen[N_NF_RANGE] = 2;
	natlen[N_NF_RANGEPARTS] = 2;
	natlen[N_PLURAL_SELECTRANGE] = 2;
	natlen[N_SEG_CONTAINING] = 1;
	natlen[N_TYPEDARRAY_CTOR] = 0;
	nat("TypedArray", N_TYPEDARRAY_CTOR);
	natlen[N_INTL_GETCANON] = 1;
	natlen[N_INTL_SUPPORTEDVALUESOF] = 1;
	natlen[N_RTF_FORMAT] = 2;
	natlen[N_RTF_PARTS] = 2;
	natlen[N_SYM_TOPRIM] = 1;
	natlen[N_DATE_TOJSON] = 1;
	natlen[N_NUM_TOSTRING] = 1;
	natlen[N_JSON_PARSE] = 2;
	natlen[N_JSON_ISRAWJSON] = 1;
	natlen[N_ITER_CONCAT] = 0;
	natlen[N_REGEX_SYM_REPLACE] = 2;
	natlen[N_REGEX_SYM_SPLIT] = 2;
	natlen[N_REGEX_SYM_MATCH] = 1;
	natlen[N_REGEX_SYM_SEARCH] = 1;
	natlen[N_REGEX_SYM_MATCHALL] = 1;
	natlen[N_REGEX_COMPILE] = 2;
	natlen[N_REGEX_ESCAPE] = 1;
	natlen[N_STR_TRIMSTART] = 0;
	natlen[N_STR_TRIMEND] = 0;
	natlen[N_MAP_GET] = 1;
	natlen[N_WMAP_GET] = 1;
	natlen[N_REFLECT_GET] = 2;
	natlen[N_REFLECT_SET] = 3;
	natlen[N_REFLECT_DEFINE] = 3;
	natlen[N_REFLECT_DELETE] = 2;
	natlen[N_REFLECT_HAS] = 2;
	natlen[N_REFLECT_DESC] = 2;
	natlen[N_REFLECT_GETPROTO] = 1;
	natlen[N_REFLECT_SETPROTO] = 2;
	natlen[N_REFLECT_ISEXT] = 1;
	natlen[N_REFLECT_PREVENT] = 1;
	natlen[N_REFLECT_OWNKEYS] = 1;
	natlen[N_REFLECT_APPLY] = 3;
	natlen[N_REFLECT_CONSTRUCT] = 2;
	natlen[N_MAP_CTOR] = 0;
	natlen[N_SET_CTOR] = 0;
	natlen[N_WEAKMAP_CTOR] = 0;
	natlen[N_WEAKSET_CTOR] = 0;
	natlen[N_MAP_GROUPBY] = 2;
	natlen[N_MAP_GETORINSERT] = 2;
	natlen[N_MAP_GETORINSERTCOMPUTED] = 2;
	natlen[N_ARR_COPYWITHIN] = 2;
	natlen[N_ARR_SLICE] = 2;
	natlen[N_ARR_SPLICE] = 2;
	natlen[N_ARR_TOSPLICED] = 2;
	natlen[N_ARR_WITH] = 2;
	natlen[N_ARR_POP] = 0;
	natlen[N_ARR_REVERSE] = 0;
	natlen[N_ARR_SHIFT] = 0;
	natlen[N_ARR_TOREVERSED] = 0;
	natlen[N_ARR_FLAT] = 0;
	natlen[N_ARR_ENTRIES] = 0;
	natlen[N_ARR_KEYS] = 0;
	natlen[N_ARR_VALUES] = 0;
	natlen[N_ARR_TOLOCALE] = 0;
	natlen[N_TD_DUR_NEGATED] = 0;
	natlen[N_TD_DUR_ABS] = 0;
	natlen[N_TD_DUR_WITH] = 1;
	natlen[N_TD_NOW_INSTANT] = 0;
	natlen[N_TD_NOW_PDATE] = 0;
	natlen[N_TD_NOW_PTIME] = 0;
	natlen[N_TD_NOW_PDT] = 0;
	natlen[N_TD_NOW_TZID] = 0;
	natlen[N_TD_NOW_ZDT] = 0;
	nat("ZonedDateTime", N_TD_ZDT_CTOR);
	nat("PlainYearMonth", N_TD_PYM_CTOR);
	nat("PlainMonthDay", N_TD_PMD_CTOR);
	nat("PlainDateTime", N_TD_PDT_CTOR);
	nat("PlainDate", N_TD_PDATE_CTOR);
	nat("PlainTime", N_TD_PTIME_CTOR);
	nat("Duration", N_TD_DURATION_CTOR);
	nat("Instant", N_TD_INSTANT_CTOR);
	setplain(tdpro[TD_PDATE], "@@toStringTag", mkstr("Temporal.PlainDate"));
	setplain(tdpro[TD_PTIME], "@@toStringTag", mkstr("Temporal.PlainTime"));
	setplain(tdpro[TD_DATETIME], "@@toStringTag", mkstr("Temporal.PlainDateTime"));
	setplain(tdpro[TD_DURATION], "@@toStringTag", mkstr("Temporal.Duration"));
	setplain(tdpro[TD_INSTANT], "@@toStringTag", mkstr("Temporal.Instant"));
	setplain(tdpro[TD_PYM], "@@toStringTag", mkstr("Temporal.PlainYearMonth"));
	setplain(tdpro[TD_PMD], "@@toStringTag", mkstr("Temporal.PlainMonthDay"));
	setplain(tdpro[TD_ZDT], "@@toStringTag", mkstr("Temporal.ZonedDateTime"));

	# expose every Temporal prototype method as its own property so that
	# its name/length descriptors and Object.getOwnPropertyNames agree
	tdmnames := array[] of {"add", "subtract", "with", "until", "since",
		"equals", "toString", "toJSON", "valueOf", "getISOFields",
		"toPlainDate", "toPlainTime", "toPlainDateTime",
		"toZonedDateTime", "withPlainTime", "withCalendar",
		"toInstant", "round", "total", "negated", "abs",
		"toLocaleString", "startOfDay", "toPlainYearMonth",
		"toPlainMonthDay", "withTimeZone", "toTemporalInstant"};
	for(tmc := TD_PDATE; tmc <= TD_ZDT; tmc++){
		tmp := ref JsRead->Obj;
		tmp.nkind = OK_PLAIN;
		tmp.cls = tmc;
		tmv := mkobj(tmp);
		for(tmn := 0; tmn < len tdmnames; tmn++){
			tnm := tdmnames[tmn];
			if(hasplain(tdpro[tmc], tnm))
				continue;
			tfv := tdgetprop(tmv, tnm);
			if(tfv.tag == VNATIVE){
				setplain(tdpro[tmc], tnm, mkn(tfv.b, tnm));
				pfset(tdpro[tmc], tnm, P_NONENUM, 1);
			}
		}
	}
	for(tgi := 0; tgi < 9; tgi++)
		pfset(tdpro[tgi], "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	namifyproto(tdpro[TD_PDATE]);
	namifyproto(tdpro[TD_PTIME]);
	namifyproto(tdpro[TD_DURATION]);
	namifyproto(tdpro[TD_INSTANT]);
	intlpro = array[10] of ref JsRead->Obj;
	for(ii := 0; ii < 10; ii++){
		ip := ref JsRead->Obj;
		ip.nkind = OK_PLAIN;
		intlpro[ii] = ip;
	}
	# DateTimeFormat
	setplain(intlpro[0], "constructor", mknative(N_DTF_CTOR));
	setplain(intlpro[0], "formatToParts", mknative(N_DTF_PARTS));
	setplain(intlpro[0], "formatRange", mknative(N_DTF_RANGE));
	setplain(intlpro[1], "formatRange",
		mkn(N_NF_RANGE, "formatRange"));
	setplain(intlpro[1], "formatRangeToParts",
		mkn(N_NF_RANGEPARTS, "formatRangeToParts"));
	pfset(intlpro[1], "formatRange", P_NONENUM, 1);
	pfset(intlpro[1], "formatRangeToParts", P_NONENUM, 1);
	setplain(intlpro[0], "formatRangeToParts", mknative(N_DTF_RANGEPARTS));
	setplain(intlpro[0], "resolvedOptions", mknative(N_DTF_RESOLVED));
	setplain(intlpro[0], "@@toStringTag", mkstr("Intl.DateTimeFormat"));
	accf := ref JsRead->Obj;
	accf.nkind = OK_ACCESSOR;
	accf.gfn = mkn(N_DTF_GETFORMAT, "get format");
	setplain(intlpro[0], "format", mkobj(accf));
	nat("get format", N_DTF_GETFORMAT);
	# NumberFormat
	setplain(intlpro[1], "constructor", mknative(N_NF_CTOR));
	setplain(intlpro[1], "formatToParts", mknative(N_NF_PARTS));
	setplain(intlpro[1], "resolvedOptions", mknative(N_NF_RESOLVED));
	setplain(intlpro[1], "@@toStringTag", mkstr("Intl.NumberFormat"));
	accn := ref JsRead->Obj;
	accn.nkind = OK_ACCESSOR;
	accn.gfn = mkn(N_NF_GETFORMAT, "get format");
	setplain(intlpro[1], "format", mkobj(accn));
	# Collator
	setplain(intlpro[2], "constructor", mknative(N_COLL_CTOR));
	setplain(intlpro[2], "compare", mknative(N_COLL_COMPARE));
	setplain(intlpro[2], "resolvedOptions", mknative(N_COLL_RESOLVED));
	setplain(intlpro[2], "@@toStringTag", mkstr("Intl.Collator"));
	# PluralRules
	setplain(intlpro[3], "constructor", mknative(N_PLURAL_CTOR));
	setplain(intlpro[3], "select", mknative(N_PLURAL_SELECT));
	setplain(intlpro[3], "selectRange",
		mkn(N_PLURAL_SELECTRANGE, "selectRange"));
	pfset(intlpro[3], "selectRange", P_NONENUM, 1);
	setplain(intlpro[3], "resolvedOptions", mknative(N_PLURAL_RESOLVED));
	setplain(intlpro[3], "@@toStringTag", mkstr("Intl.PluralRules"));
	# ListFormat
	setplain(intlpro[4], "constructor", mknative(N_LIST_CTOR));
	setplain(intlpro[4], "format", mknative(N_LIST_FORMAT));
	setplain(intlpro[4], "formatToParts", mknative(N_LIST_PARTS));
	setplain(intlpro[4], "resolvedOptions", mknative(N_LIST_RESOLVED));
	setplain(intlpro[4], "@@toStringTag", mkstr("Intl.ListFormat"));
	# RelativeTimeFormat
	setplain(intlpro[5], "constructor", mknative(N_RTF_CTOR));
	setplain(intlpro[5], "format", mknative(N_RTF_FORMAT));
	setplain(intlpro[5], "formatToParts", mknative(N_RTF_PARTS));
	setplain(intlpro[5], "resolvedOptions", mknative(N_RTF_RESOLVED));
	setplain(intlpro[5], "@@toStringTag", mkstr("Intl.RelativeTimeFormat"));
	# Segmenter
	setplain(intlpro[6], "constructor", mknative(N_SEG_CTOR));
	setplain(intlpro[6], "segment", mknative(N_SEG_SEGMENT));
	setplain(intlpro[6], "resolvedOptions", mknative(N_SEG_RESOLVED));
	setplain(intlpro[6], "@@toStringTag", mkstr("Intl.Segmenter"));
	# DisplayNames
	setplain(intlpro[7], "constructor", mknative(N_DISP_CTOR));
	setplain(intlpro[7], "of", mknative(N_DISP_OF));
	setplain(intlpro[7], "resolvedOptions", mknative(N_DISP_RESOLVED));
	setplain(intlpro[7], "@@toStringTag", mkstr("Intl.DisplayNames"));
	# DurationFormat
	setplain(intlpro[8], "constructor", mknative(N_DUR_CTOR));
	setplain(intlpro[8], "format", mknative(N_DUR_FORMAT));
	setplain(intlpro[8], "formatToParts", mknative(N_DUR_PARTS));
	setplain(intlpro[8], "resolvedOptions", mknative(N_DUR_RESOLVED));
	setplain(intlpro[8], "@@toStringTag", mkstr("Intl.DurationFormat"));
	# Locale
	setplain(intlpro[9], "constructor", mkn(N_LOCALE_CTOR, "Locale"));
	setplain(intlpro[9], "toString", mkn(N_LOCALE_TOSTRING, "toString"));
	setplain(intlpro[9], "maximize", mkn(N_LOCALE_MAX, "maximize"));
	setplain(intlpro[9], "minimize", mkn(N_LOCALE_MIN, "minimize"));
	setplain(intlpro[9], "getCalendars", mkn(N_LOCALE_GETCAL, "getCalendars"));
	setplain(intlpro[9], "getCollations", mkn(N_LOCALE_GETCOLL, "getCollations"));
	setplain(intlpro[9], "getHourCycles", mkn(N_LOCALE_GETHOUR, "getHourCycles"));
	setplain(intlpro[9], "getNumberingSystems", mkn(N_LOCALE_GETNUM, "getNumberingSystems"));
	setplain(intlpro[9], "getTimeZones", mkn(N_LOCALE_GETTZ, "getTimeZones"));
	setplain(intlpro[9], "getTextInfo", mkn(N_LOCALE_GETTEXT, "getTextInfo"));
	lnames := array[] of {"language", "script", "region", "baseName",
		"calendar", "collation", "hourCycle", "numberingSystem",
		"caseFirst", "numeric", "timeZone", "textInfo", "weekInfo"};
	for(li := 0; li < len lnames; li++){
		la := ref JsRead->Obj;
		la.nkind = OK_ACCESSOR;
		la.gfn = mklget(lnames[li]);
		setplain(intlpro[9], lnames[li], mkobj(la));
	}
	setplain(intlpro[9], "getWeekInfo", mknative(N_LOCALE_GETWEEK));
	setplain(intlpro[9], "@@toStringTag", mkstr("Intl.Locale"));
	for(ii = 0; ii < 10; ii++)
		namifyproto(intlpro[ii]);
	intlns = ref JsRead->Obj;
	intlns.nkind = OK_PLAIN;
	setplain(intlns, "getCanonicalLocales", mkn(N_INTL_GETCANON, "getCanonicalLocales"));
	setplain(intlns, "supportedValuesOf", mkn(N_INTL_SUPPORTEDVALUESOF, "supportedValuesOf"));
	setplain(intlns, "DateTimeFormat", mkn(N_DTF_CTOR, "DateTimeFormat"));
	setplain(intlns, "NumberFormat", mkn(N_NF_CTOR, "NumberFormat"));
	setplain(intlns, "Collator", mkn(N_COLL_CTOR, "Collator"));
	setplain(intlns, "PluralRules", mkn(N_PLURAL_CTOR, "PluralRules"));
	setplain(intlns, "ListFormat", mkn(N_LIST_CTOR, "ListFormat"));
	setplain(intlns, "RelativeTimeFormat", mkn(N_RTF_CTOR, "RelativeTimeFormat"));
	setplain(intlns, "Segmenter", mkn(N_SEG_CTOR, "Segmenter"));
	setplain(intlns, "DisplayNames", mkn(N_DISP_CTOR, "DisplayNames"));
	setlns := intlns;
	setplain(setlns, "DurationFormat", mkn(N_DUR_CTOR, "DurationFormat"));
	setplain(setlns, "Locale", mkn(N_LOCALE_CTOR, "Locale"));
	setplain(intlns, "@@toStringTag", mkstr("Intl"));
	setg(g, "Intl", mkobj(intlns));
	nat("DateTimeFormat", N_DTF_CTOR);
	nat("NumberFormat", N_NF_CTOR);
	nat("Collator", N_COLL_CTOR);
	nat("PluralRules", N_PLURAL_CTOR);
	nat("ListFormat", N_LIST_CTOR);
	nat("RelativeTimeFormat", N_RTF_CTOR);
	nat("Segmenter", N_SEG_CTOR);
	nat("DisplayNames", N_DISP_CTOR);
	nat("DurationFormat", N_DUR_CTOR);
	nat("Locale", N_LOCALE_CTOR);
	nat("getCanonicalLocales", N_INTL_GETCANON);
	nat("supportedValuesOf", N_INTL_SUPPORTEDVALUESOF);
	setplain(tns, "@@toStringTag", mkstr("Temporal"));
	pfset(tns, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	setg(g, "Temporal", mkobj(tns));
	regexproto = ref JsRead->Obj;
	regexproto.nkind = OK_PLAIN;
	setplain(regexproto, "constructor", mkn(N_REGEX_CTOR, "constructor"));
	setplain(regexproto, "@@match",
		mkn(N_REGEX_SYM_MATCH, "[Symbol.match]"));
	setplain(regexproto, "@@replace",
		mkn(N_REGEX_SYM_REPLACE, "[Symbol.replace]"));
	setplain(regexproto, "@@search",
		mkn(N_REGEX_SYM_SEARCH, "[Symbol.search]"));
	setplain(regexproto, "@@split",
		mkn(N_REGEX_SYM_SPLIT, "[Symbol.split]"));
	setplain(regexproto, "@@matchAll",
		mkn(N_REGEX_SYM_MATCHALL, "[Symbol.matchAll]"));
	setplain(regexproto, "exec", mkn(N_REGEX_EXEC, "exec"));
	setplain(regexproto, "test", mkn(N_REGEX_TEST, "test"));
	setplain(regexproto, "exec", mkn(N_REGEX_EXEC, "exec"));
	setplain(regexproto, "toString", mkn(N_REGEX_TOSTRING, "toString"));
	setplain(regexproto, "compile", mkn(N_REGEX_COMPILE, "compile"));
	rga := ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETG, "get global");
	setplain(regexproto, "global", mkobj(rga));
	rga = ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETI, "get ignoreCase");
	setplain(regexproto, "ignoreCase", mkobj(rga));
	rga = ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETM, "get multiline");
	setplain(regexproto, "multiline", mkobj(rga));
	rga = ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETS, "get dotAll");
	setplain(regexproto, "dotAll", mkobj(rga));
	rga = ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETU, "get unicode");
	setplain(regexproto, "unicode", mkobj(rga));
	rga = ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETV, "get unicodeSets");
	setplain(regexproto, "unicodeSets", mkobj(rga));
	rga = ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETY, "get sticky");
	setplain(regexproto, "sticky", mkobj(rga));
	rga = ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETD, "get hasIndices");
	setplain(regexproto, "hasIndices", mkobj(rga));
	rga = ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETSOURCE, "get source");
	setplain(regexproto, "source", mkobj(rga));
	rga = ref JsRead->Obj;
	rga.nkind = OK_ACCESSOR;
	rga.gfn = mkn(N_REG_GETFLAGS, "get flags");
	setplain(regexproto, "flags", mkobj(rga));
	namifyproto(regexproto);
	setg(g, "RegExp", mknative(N_REGEX_CTOR));
	rgnp := getnatprop(N_REGEX_CTOR);
	for(ri := N_REG_D1; ri <= N_REG_D9; ri++){
		ra := ref JsRead->Obj;
		ra.nkind = OK_ACCESSOR;
		ra.gfn = mknative(ri);
		nm := "$" + sys->sprint("%d", ri - N_REG_D1 + 1);
		setplain(rgnp, nm, mkobj(ra));
		nat("get " + nm, ri);
	}
	ralias := array[6] of string;
	ralias[0] = "input";
	ralias[1] = "$_";
	ralias[2] = "lastMatch";
	ralias[3] = "$&";
	ralias[4] = "lastParen";
	ralias[5] = "$+";
	for(ri = 0; ri < 6; ri++){
		ra := ref JsRead->Obj;
		ra.nkind = OK_ACCESSOR;
		ra.gfn = mknative(N_REG_INPUT + ri / 2);
		setplain(rgnp, ralias[ri], mkobj(ra));
		nat("get " + ralias[ri], N_REG_INPUT + ri / 2);
	}
	rleft := ref JsRead->Obj;
	rleft.nkind = OK_ACCESSOR;
	rleft.gfn = mkn(N_REG_LEFT, "get left");
	setplain(rgnp, "leftContext", mkobj(rleft));
	setplain(rgnp, "$`", mkobj(rleft));
	nat("get leftContext", N_REG_LEFT);
	rright := ref JsRead->Obj;
	rright.nkind = OK_ACCESSOR;
	rright.gfn = mkn(N_REG_RIGHT, "get right");
	setplain(rgnp, "rightContext", mkobj(rright));
	setplain(rgnp, "$'", mkobj(rright));
	nat("get rightContext", N_REG_RIGHT);
	rgx := getnatprop(N_REGEX_CTOR);
	setplain(rgx, "prototype", mkobj(regexproto));
	setg(g, "Proxy", mkn(N_PROXY_CTOR, "Proxy"));
	setg(g, "Iterator", mknative(N_ITER_CTOR));
	iterproto = ref JsRead->Obj;
	iterproto.nkind = OK_PLAIN;
	setplain(iterproto, "map", mkn(N_ITER_MAP, "map"));
	setplain(iterproto, "filter", mkn(N_ITER_FILTER, "filter"));
	setplain(iterproto, "take", mkn(N_ITER_TAKE, "take"));
	setplain(iterproto, "drop", mkn(N_ITER_DROP, "drop"));
	setplain(iterproto, "flatMap", mkn(N_ITER_FLATMAP, "flatMap"));
	setplain(iterproto, "reduce", mkn(N_ITER_REDUCE, "reduce"));
	setplain(iterproto, "toArray", mkn(N_ITER_TOARRAY, "toArray"));
	setplain(iterproto, "forEach", mkn(N_ITER_FOREACH, "forEach"));
	setplain(iterproto, "some", mkn(N_ITER_SOME, "some"));
	setplain(iterproto, "every", mkn(N_ITER_EVERY, "every"));
	setplain(iterproto, "find", mkn(N_ITER_FIND, "find"));
	setplain(iterproto, "constructor", mkn(N_ITER_CTOR, "constructor"));
	setplain(iterproto, "@@iterator", mknative(N_VALUEOF));
	setplain(iterproto, "@@toStringTag", mkstr("Iterator"));
	pfset(iterproto, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	inhide := array[] of {"map", "filter", "take", "drop", "flatMap",
		"reduce", "toArray", "forEach", "some", "every", "find",
		"constructor", "@@iterator"};
	for(ihi := 0; ihi < len inhide; ihi++)
		markhidden(iterproto, inhide[ihi]);
	setg(g, "Int8Array", mknative(N_TA_INT8));
	u8p := getnatprop(N_TA_INT8 + 1);
	setplain(u8p, "fromHex", mkn(N_TA_FROMHEX, "fromHex"));
	setplain(u8p, "fromBase64", mkn(N_TA_FROMB64, "fromBase64"));
	setg(g, "Uint8Array", mknative(N_TA_UINT8));
	setg(g, "Uint8ClampedArray", mknative(N_TA_UINT8C));
	setg(g, "Int16Array", mknative(N_TA_INT16));
	setg(g, "Uint16Array", mknative(N_TA_UINT16));
	setg(g, "Int32Array", mknative(N_TA_INT32));
	setg(g, "Uint32Array", mknative(N_TA_UINT32));
	setg(g, "Float32Array", mknative(N_TA_FLOAT32));
	setg(g, "Float64Array", mknative(N_TA_FLOAT64));
	setg(g, "BigInt64Array", mknative(N_TA_BIGINT64));
	setg(g, "BigUint64Array", mknative(N_TA_BIGUINT64));
	setg(g, "ArrayBuffer", mknative(N_ABUF_CTOR));
	setg(g, "SharedArrayBuffer", mknative(N_SAB_CTOR));
	sabproto = ref JsRead->Obj;
	sabproto.nkind = OK_PLAIN;
	setplain(sabproto, "constructor", mkn(N_SAB_CTOR, "constructor"));
	setplain(sabproto, "slice", mkn(N_SAB_SLICE, "slice"));
	setplain(sabproto, "grow", mkn(N_SAB_GROW, "grow"));
	saba := ref JsRead->Obj;
	saba.nkind = OK_ACCESSOR;
	saba.gfn = mkn(N_SAB_MAXLEN, "get maxByteLength");
	setplain(sabproto, "maxByteLength", mkobj(saba));
	sabb := ref JsRead->Obj;
	sabb.nkind = OK_ACCESSOR;
	sabb.gfn = mkn(N_SAB_GROWABLE, "get growable");
	setplain(sabproto, "growable", mkobj(sabb));
	sabc := ref JsRead->Obj;
	sabc.nkind = OK_ACCESSOR;
	sabc.gfn = mkn(N_SAB_TAG, "get [Symbol.toStringTag]");
	setplain(sabproto, "@@toStringTag", mkobj(sabc));
	sabp := getnatprop(N_SAB_CTOR);
	setplain(sabp, "prototype", mkobj(sabproto));
	atom := ref JsRead->Obj;
	atom.nkind = OK_PLAIN;
	setplain(atom, "add", mkn(N_ATOMICS_ADD, "add"));
	setplain(atom, "sub", mkn(N_ATOMICS_SUB, "sub"));
	setplain(atom, "and", mkn(N_ATOMICS_AND, "and"));
	setplain(atom, "or", mkn(N_ATOMICS_OR, "or"));
	setplain(atom, "xor", mkn(N_ATOMICS_XOR, "xor"));
	setplain(atom, "exchange", mkn(N_ATOMICS_EXCHANGE, "exchange"));
	setplain(atom, "compareExchange", mkn(N_ATOMICS_CMPXCHG, "compareExchange"));
	setplain(atom, "load", mkn(N_ATOMICS_LOAD, "load"));
	setplain(atom, "store", mkn(N_ATOMICS_STORE, "store"));
	setplain(atom, "isLockFree", mkn(N_ATOMICS_ISLOCKFREE, "isLockFree"));
	setplain(atom, "wait", mkn(N_ATOMICS_WAIT, "wait"));
	setplain(atom, "notify", mkn(N_ATOMICS_NOTIFY, "notify"));
	setplain(atom, "waitAsync", mkn(N_ATOMICS_WAITASYNC, "waitAsync"));
	setplain(atom, "pause", mkn(N_ATOMICS_PAUSE, "pause"));
	setplain(atom, "@@toStringTag", mkstr("Atomics"));
	setg(g, "Atomics", mkobj(atom));
	setg(g, "DataView", mknative(N_DVIEW_CTOR));
	dvproto = ref JsRead->Obj;
	dvproto.nkind = OK_PLAIN;
	setplain(dvproto, "getInt8", mkn(N_DV_GET8, "getInt8"));
	setplain(dvproto, "setInt8", mkn(N_DV_SET8, "setInt8"));
	setplain(dvproto, "getFloat16", mkn(N_DV_GETF16, "getFloat16"));
	setplain(dvproto, "setFloat16", mkn(N_DV_SETF16, "setFloat16"));
	setplain(dvproto, "getUint8", mkn(N_DV_GETB8, "getUint8"));
	setplain(dvproto, "setUint8", mkn(N_DV_SETB8, "setUint8"));
	setplain(dvproto, "getInt16", mkn(N_DV_GET16, "getInt16"));
	setplain(dvproto, "setInt16", mkn(N_DV_SET16, "setInt16"));
	setplain(dvproto, "getUint16", mkn(N_DV_GETB16, "getUint16"));
	setplain(dvproto, "setUint16", mkn(N_DV_SETB16, "setUint16"));
	setplain(dvproto, "getInt32", mkn(N_DV_GET32, "getInt32"));
	setplain(dvproto, "setInt32", mkn(N_DV_SET32, "setInt32"));
	setplain(dvproto, "getUint32", mkn(N_DV_GETB32, "getUint32"));
	setplain(dvproto, "setUint32", mkn(N_DV_SETB32, "setUint32"));
	setplain(dvproto, "getFloat32", mkn(N_DV_GETF32, "getFloat32"));
	setplain(dvproto, "setFloat32", mkn(N_DV_SETF32, "setFloat32"));
	setplain(dvproto, "getFloat64", mkn(N_DV_GETF64, "getFloat64"));
	setplain(dvproto, "setFloat64", mkn(N_DV_SETF64, "setFloat64"));
	setplain(dvproto, "constructor", mkn(N_DVIEW_CTOR, "constructor"));
	setplain(dvproto, "getBigInt64", mkn(N_DV_GETBI64, "getBigInt64"));
	setplain(dvproto, "setBigInt64", mkn(N_DV_SETBI64, "setBigInt64"));
	setplain(dvproto, "getBigUint64", mkn(N_DV_GETBU64, "getBigUint64"));
	setplain(dvproto, "setBigUint64", mkn(N_DV_SETBU64, "setBigUint64"));
	nat("get byteLength", N_DV_GETLEN);
	nat("get byteOffset", N_DV_GETOFF);
	acc2 := ref JsRead->Obj;
	acc2.nkind = OK_ACCESSOR;
	acc2.gfn = mkn(N_DV_GETLEN, "get byteLength");
	setplain(dvproto, "byteLength", mkobj(acc2));
	acc3 := ref JsRead->Obj;
	acc3.nkind = OK_ACCESSOR;
	acc3.gfn = mkn(N_DV_GETOFF, "get byteOffset");
	setplain(dvproto, "byteOffset", mkobj(acc3));
	setg(g, "BigInt", mknative(N_BIGINT_CTOR));
	bigp := getnatprop(N_BIGINT_CTOR);
	setplain(bigp, "asIntN", mkn(N_BIGINT_ASINT, "asIntN"));
	setplain(bigp, "asUintN", mkn(N_BIGINT_ASUINT, "asUintN"));
	bigproto = ref JsRead->Obj;
	bigproto.nkind = OK_PLAIN;
	setplain(bigproto, "constructor", mkn(N_BIGINT_CTOR, "BigInt"));
	setplain(bigproto, "toString", mkn(N_BIGINT_TOSTRING, "toString"));
	setplain(bigproto, "valueOf", mkn(N_VALUEOF, "valueOf"));
	setplain(bigproto, "@@toStringTag", mkstr("BigInt"));
	pfset(bigproto, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	setplain(bigp, "prototype", mkobj(bigproto));
	abp := getnatprop(N_ABUF_CTOR);
	setplain(abp, "isView", mkn(N_ABUF_ISVIEW, "isView"));
	prox := getnatprop(N_PROXY_CTOR);
	setplain(prox, "revocable", mkn(N_PROXY_REVOCABLE, "revocable"));
	setg(g, "Set", mknative(N_SET_CTOR));
	setg(g, "WeakMap", mknative(N_WEAKMAP_CTOR));
	setg(g, "WeakSet", mknative(N_WEAKSET_CTOR));
	for(spi := 0; spi < 4; spi++){
		scvo: ref JsRead->Obj;
		if(spi == 0)
			scvo = getnatprop(N_MAP_CTOR);
		else if(spi == 1)
			scvo = getnatprop(N_SET_CTOR);
		else if(spi == 2)
			scvo = getnatprop(N_WEAKMAP_CTOR);
		else
			scvo = getnatprop(N_WEAKSET_CTOR);
		spp := ref JsRead->Obj;
		spp.nkind = OK_ACCESSOR;
		spp.gfn = mkn(N_SPECIES_GET,
			"get [Symbol.species]");
		setplain(scvo, "@@species", mkobj(spp));
	}
	setg(g, "Promise", mknative(N_PROMISE_CTOR));
	prc := getnatprop(N_PROMISE_CTOR);
	spa := ref JsRead->Obj;
	spa.nkind = OK_ACCESSOR;
	spa.gfn = mkn(N_SPECIES_GET, "get [Symbol.species]");
	setplain(prc, "@@species", mkobj(spa));
	mapproto = ref JsRead->Obj;
	mapproto.nkind = OK_PLAIN;
	setplain(mapproto, "constructor", mkn(N_MAP_CTOR, "constructor"));
	setplain(mapproto, "set", mkn(N_MAP_SET, "set"));
	setplain(mapproto, "get", mkn(N_MAP_GET, "get"));
	setplain(mapproto, "has", mkn(N_MAP_HAS, "has"));
	setplain(mapproto, "delete", mkn(N_MAP_DELETE, "delete"));
	setplain(mapproto, "clear", mkn(N_MAP_CLEAR, "clear"));
	setplain(mapproto, "forEach", mkn(N_MAP_FOREACH, "forEach"));
	setplain(mapproto, "entries", mkn(N_MAP_ENTRIES, "entries"));
	setplain(mapproto, "keys", mkn(N_MAP_KEYS, "keys"));
	setplain(mapproto, "values", mkn(N_MAP_VALUES, "values"));
	setplain(mapproto, "getOrInsert", mkn(N_MAP_GETORINSERT, "getOrInsert"));
	setplain(mapproto, "getOrInsertComputed", mkn(N_MAP_GETORINSERTCOMPUTED, "getOrInsertComputed"));
	setplain(mapproto, "@@iterator", mknative(N_MAP_ENTRIES));
	setplain(mapproto, "@@toStringTag", mkstr("Map"));
	pfset(mapproto, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	msz := ref JsRead->Obj;
	msz.nkind = OK_ACCESSOR;
	msz.gfn = mkn(N_MAP_SIZE, "get size");
	setplain(mapproto, "size", mkobj(msz));
	setproto = ref JsRead->Obj;
	setproto.nkind = OK_PLAIN;
	setplain(setproto, "constructor", mkn(N_SET_CTOR, "constructor"));
	setplain(setproto, "add", mkn(N_SET_ADD, "add"));
	setplain(setproto, "has", mkn(N_SET_HAS, "has"));
	setplain(setproto, "delete", mkn(N_SET_DELETE, "delete"));
	setplain(setproto, "clear", mkn(N_SET_CLEAR, "clear"));
	setplain(setproto, "forEach", mkn(N_SET_FOREACH, "forEach"));
	setplain(setproto, "entries", mkn(N_SET_ENTRIES, "entries"));
	setplain(setproto, "keys", mkn(N_SET_KEYS, "keys"));
	setplain(setproto, "values", mkn(N_SET_VALUES, "values"));
	setplain(setproto, "union", mkn(N_SET_UNION, "union"));
	setplain(setproto, "intersection", mkn(N_SET_INTERSECTION, "intersection"));
	setplain(setproto, "difference", mkn(N_SET_DIFFERENCE, "difference"));
	setplain(setproto, "symmetricDifference", mkn(N_SET_SYMMETRIC, "symmetricDifference"));
	setplain(setproto, "isSubsetOf", mkn(N_SET_ISSUBSET, "isSubsetOf"));
	setplain(setproto, "isSupersetOf", mkn(N_SET_ISSUPERSET, "isSupersetOf"));
	setplain(setproto, "isDisjointFrom", mkn(N_SET_ISDISJOINT, "isDisjointFrom"));
	setplain(setproto, "keys", mkn(N_SET_VALUES, "keys"));
	setplain(setproto, "@@iterator", mknative(N_SET_VALUES));
	setplain(setproto, "@@toStringTag", mkstr("Set"));
	pfset(setproto, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	ssz := ref JsRead->Obj;
	ssz.nkind = OK_ACCESSOR;
	ssz.gfn = mkn(N_SET_SIZE, "get size");
	setplain(setproto, "size", mkobj(ssz));

	wmapproto = ref JsRead->Obj;
	wmapproto.nkind = OK_PLAIN;
	setplain(wmapproto, "constructor", mkn(N_WEAKMAP_CTOR, "constructor"));
	setplain(wmapproto, "set", mkn(N_WMAP_SET, "set"));
	setplain(wmapproto, "get", mkn(N_WMAP_GET, "get"));
	setplain(wmapproto, "has", mkn(N_WMAP_HAS, "has"));
	setplain(wmapproto, "delete", mkn(N_WMAP_DELETE, "delete"));
	setplain(wmapproto, "@@toStringTag", mkstr("WeakMap"));
	pfset(wmapproto, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	wsetproto = ref JsRead->Obj;
	wsetproto.nkind = OK_PLAIN;
	setplain(wsetproto, "constructor", mkn(N_WEAKSET_CTOR, "constructor"));
	setplain(wsetproto, "add", mkn(N_WSET_ADD, "add"));
	setplain(wsetproto, "has", mkn(N_WSET_HAS, "has"));
	setplain(wsetproto, "delete", mkn(N_WSET_DELETE, "delete"));
	setplain(wsetproto, "@@toStringTag", mkstr("WeakSet"));
	pfset(wsetproto, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);

	promiseproto = ref JsRead->Obj;
	promiseproto.nkind = OK_PLAIN;
	promiseproto.proto = objproto;
	setplain(promiseproto, "constructor",
		mkn(N_PROMISE_CTOR, "constructor"));
	setplain(promiseproto, "@@toStringTag", mkstr("Promise"));
	pfset(promiseproto, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	setplain(promiseproto, "then", mkn(N_THEN, "then"));
	setplain(promiseproto, "catch", mkn(N_CATCH, "catch"));
	setplain(promiseproto, "finally", mkn(N_PROMISE_FINALLY, "finally"));
	refl := ref JsRead->Obj;
	refl.nkind = OK_PLAIN;
	setplain(refl, "get", mkn(N_REFLECT_GET, "get"));
	setplain(refl, "set", mkn(N_REFLECT_SET, "set"));
	setplain(refl, "has", mkn(N_REFLECT_HAS, "has"));
	setplain(refl, "deleteProperty", mkn(N_REFLECT_DELETE, "deleteProperty"));
	setplain(refl, "ownKeys", mkn(N_REFLECT_OWNKEYS, "ownKeys"));
	setplain(refl, "defineProperty", mkn(N_REFLECT_DEFINE, "defineProperty"));
	setplain(refl, "getOwnPropertyDescriptor", mkn(N_REFLECT_DESC, "getOwnPropertyDescriptor"));
	setplain(refl, "getPrototypeOf", mkn(N_REFLECT_GETPROTO, "getPrototypeOf"));
	setplain(refl, "setPrototypeOf", mkn(N_REFLECT_SETPROTO, "setPrototypeOf"));
	setplain(refl, "isExtensible", mkn(N_REFLECT_ISEXT, "isExtensible"));
	setplain(refl, "preventExtensions", mkn(N_REFLECT_PREVENT, "preventExtensions"));
	setplain(refl, "apply", mkn(N_REFLECT_APPLY, "apply"));
	setplain(refl, "construct", mkn(N_REFLECT_CONSTRUCT, "construct"));
	setplain(refl, "@@toStringTag", mkstr("Reflect"));
	setg(g, "Reflect", mkobj(refl));
	gobj := ref JsRead->Obj;
	gobj.nkind = OK_GLOBAL;
	curgobj = gobj;
	setg(g, "globalThis", mkobj(gobj));
	d262 := ref JsRead->Obj;
	d262.nkind = OK_PLAIN;
	setplain(d262, "global", mkobj(gobj));
	setplain(d262, "gc", mkn(N_GC, "gc"));
	setplain(d262, "detachArrayBuffer", mkn(N_DETACH, "detachArrayBuffer"));
	setplain(d262, "evalScript", mkn(N_EVALSCRIPT, "evalScript"));
	setplain(d262, "createRealm", mkn(N_CREATEREALM, "createRealm"));
	setg(g, "$262", mkobj(d262));
	uninitv = ref JsRead->Obj;
	uninitv.nkind = OK_PLAIN;
	errorproto = ref JsRead->Obj;
	errorproto.nkind = OK_PLAIN;
	setplain(errorproto, "name", mkstr("Error"));
	setplain(errorproto, "message", mkstr(""));
	setplain(errorproto, "toString", mkn(N_ERR_TOSTRING, "toString"));
	errprotos = array[8] of ref JsRead->Obj;
	errprotos[E_ERROR] = errorproto;
	for(ek := E_TYPE; ek <= E_TEST; ek++){
		ep := ref JsRead->Obj;
		ep.nkind = OK_PLAIN;
		ep.proto = errorproto;
		setplain(ep, "name", mkstr(errname(ek)));
		setplain(ep, "message", mkstr(""));
		setplain(ep, "constructor",
			mkn(errctor(ek), errname(ek)));
		errprotos[ek] = ep;
	}
	objproto = ref JsRead->Obj;
	objproto.nkind = OK_PLAIN;
	setplain(objproto, "hasOwnProperty", mkn(N_HASOWN, "hasOwnProperty"));
	setplain(objproto, "propertyIsEnumerable", mkn(N_PROPENUM, "propertyIsEnumerable"));
	setplain(objproto, "toString", mkn(N_OBJ_TOSTRING, "toString"));
	setplain(objproto, "valueOf", mkn(N_VALUEOF, "valueOf"));
	setplain(objproto, "isPrototypeOf", mkn(N_OBJ_ISPROTO, "isPrototypeOf"));
	setplain(objproto, "__defineGetter__", mkn(N_OBJ_DEFGETTER, "__defineGetter__"));
	setplain(objproto, "__defineSetter__", mkn(N_OBJ_DEFSETTER, "__defineSetter__"));
	setplain(objproto, "__lookupGetter__", mkn(N_OBJ_LOOKGETTER, "__lookupGetter__"));
	setplain(objproto, "__lookupSetter__", mkn(N_OBJ_LOOKSETTER, "__lookupSetter__"));
	pa := ref JsRead->Obj;
	pa.nkind = OK_ACCESSOR;
	pa.gfn = mkn(N_OBJ_PROTOACC, "get __proto__");
	setplain(objproto, "__proto__", mkobj(pa));
	setplain(objproto, "constructor", mkn(N_OBJECT_CTOR, "constructor"));
	arrproto = ref JsRead->Obj;
	arrproto.nkind = OK_PLAIN;
	setplain(arrproto, "length", mkint(0));
	pfset(arrproto, "length", P_NONENUM, 1);
	setplain(arrproto, "join", mkn(N_ARR_JOIN, "join"));
	setplain(arrproto, "push", mkn(N_ARR_PUSH, "push"));
	setplain(arrproto, "pop", mkn(N_ARR_POP, "pop"));
	setplain(arrproto, "slice", mkn(N_ARR_SLICE, "slice"));
	setplain(arrproto, "indexOf", mkn(N_ARR_INDEXOF, "indexOf"));
	setplain(arrproto, "forEach", mkn(N_ARR_FOREACH, "forEach"));
	setplain(arrproto, "map", mkn(N_ARR_MAP, "map"));
	setplain(arrproto, "filter", mkn(N_ARR_FILTER, "filter"));
	setplain(arrproto, "concat", mkn(N_ARR_CONCAT, "concat"));
	setplain(arrproto, "reverse", mkn(N_ARR_REVERSE, "reverse"));
	setplain(arrproto, "sort", mkn(N_ARR_SORT, "sort"));
	setplain(arrproto, "includes", mkn(N_ARR_INCLUDES, "includes"));
	setplain(arrproto, "every", mkn(N_ARR_EVERY, "every"));
	setplain(arrproto, "some", mkn(N_ARR_SOME, "some"));
	setplain(arrproto, "reduce", mkn(N_ARR_REDUCE, "reduce"));
	setplain(arrproto, "reduceRight", mkn(N_ARR_REDUCER, "reduceRight"));
	setplain(arrproto, "lastIndexOf", mkn(N_ARR_LASTINDEX, "lastIndexOf"));
	setplain(arrproto, "splice", mkn(N_ARR_SPLICE, "splice"));
	setplain(arrproto, "fill", mkn(N_ARR_FILL, "fill"));
	setplain(arrproto, "find", mkn(N_ARR_FIND, "find"));
	setplain(arrproto, "findIndex", mkn(N_ARR_FINDINDEX, "findIndex"));
	setplain(arrproto, "copyWithin", mkn(N_ARR_COPYWITHIN, "copyWithin"));
	setplain(arrproto, "at", mkn(N_ARR_AT, "at"));
	setplain(arrproto, "flat", mkn(N_ARR_FLAT, "flat"));
	setplain(arrproto, "flatMap", mkn(N_ARR_FLATMAP, "flatMap"));
	setplain(arrproto, "entries", mkn(N_ARR_ENTRIES, "entries"));
	setplain(arrproto, "keys", mkn(N_ARR_KEYS, "keys"));
	setplain(arrproto, "values", mkn(N_ARR_VALUES, "values"));
	setplain(arrproto, "hasOwnProperty", mkn(N_HASOWN, "hasOwnProperty"));
	setplain(arrproto, "isPrototypeOf", mkn(N_OBJ_ISPROTO, "isPrototypeOf"));
	setplain(arrproto, "constructor", mkn(N_ARRAY_CTOR, "constructor"));
	setplain(arrproto, "@@iterator", mkn(N_ARR_VALUES, "values"));
	uns := ref JsRead->Obj;
	uns.nkind = OK_PLAIN;
	uns.nullproto = 1;
	unames := array[] of {"at", "copyWithin", "entries", "fill",
		"find", "findIndex", "findLast", "findLastIndex",
		"flat", "flatMap", "includes", "keys", "toReversed",
		"toSorted", "toSpliced", "values"};
	for(ui := 0; ui < len unames; ui++)
		setplain(uns, unames[ui], mkbool(1));
	setplain(arrproto, "@@unscopables", mkobj(uns));
	pfset(arrproto, "@@unscopables", P_NONENUM | P_NONWRITE, 1);
	setplain(arrproto, "findLast", mkn(N_ARR_FINDLAST, "findLast"));
	setplain(arrproto, "findLastIndex", mkn(N_ARR_FINDLASTIDX, "findLastIndex"));
	setplain(arrproto, "toSpliced", mkn(N_ARR_TOSPLICED, "toSpliced"));
	setplain(arrproto, "toReversed", mkn(N_ARR_TOREVERSED, "toReversed"));
	setplain(arrproto, "toSorted", mkn(N_ARR_TOSORTED, "toSorted"));
	setplain(arrproto, "with", mkn(N_ARR_WITH, "with"));
	setplain(arrproto, "toLocaleString", mkn(N_ARR_TOLOCALE, "toLocaleString"));
	setplain(arrproto, "toString", mkn(N_ARR_TOSTRING, "toString"));
	setplain(arrproto, "shift", mkn(N_ARR_SHIFT, "shift"));
	setplain(arrproto, "unshift", mkn(N_ARR_UNSHIFT, "unshift"));
	taproto = ref JsRead->Obj;
	taproto.nkind = OK_PLAIN;
	tamet := array[] of {"at", "copyWithin", "entries", "every", "fill",
		"filter", "find", "findIndex", "findLast", "findLastIndex",
		"forEach", "includes", "indexOf", "join", "keys",
		"lastIndexOf", "map", "reduce", "reduceRight", "reverse",
		"some", "sort", "toLocaleString", "toReversed", "toSorted",
		"values", "with"};
	for(i := 0; i < arrproto.nprop; i++){
		nm := arrproto.props[i].name;
		okm := 0;
		for(tk := 0; tk < len tamet; tk++)
			if(nm == tamet[tk])
				okm = 1;
		if(nm == "@@iterator")
			okm = 1;
		if(!okm)
			continue;
		setplain(taproto, nm,
			tafn(arrproto.props[i].val, nm));
	}
	setplain(taproto, "set", tafn(mknative(N_TA_SET), "set"));
	setplain(taproto, "toHex", tafn(mkn(N_TA_TOHEX, "toHex"), "toHex"));
	setplain(taproto, "setFromHex",
		tafn(mkn(N_TA_SETFROMHEX, "setFromHex"), "setFromHex"));
	setplain(taproto, "toBase64",
		tafn(mkn(N_TA_TOB64, "toBase64"), "toBase64"));
	setplain(taproto, "setFromBase64",
		tafn(mkn(N_TA_SETFROMB64, "setFromBase64"), "setFromBase64"));
	setplain(taproto, "subarray", tafn(mknative(N_TA_SUBARRAY), "subarray"));
	setplain(taproto, "slice", tafn(mknative(N_TA_SLICE), "slice"));
	spt := ref JsRead->Obj;
	spt.nkind = OK_ACCESSOR;
	spt.gfn = mkn(N_TA_TAG, "get [Symbol.toStringTag]");
	setplain(taproto, "@@toStringTag", mkobj(spt));
	tgns := array[] of {"length", "byteLength", "byteOffset",
		"buffer"};
	tgids := array[] of {N_TA_GETLEN, N_TA_GETBYTELEN,
		N_TA_GETBYTEOFF, N_TA_GETBUF};
	for(tgj := 0; tgj < 4; tgj++){
		tgn := tgns[tgj];
		tgid := tgids[tgj];
		tga := ref JsRead->Obj;
		tga.nkind = OK_ACCESSOR;
		tga.gfn = mkn(tgid, "get " + tgn);
		setplain(taproto, tgn, mkobj(tga));
		markhidden(taproto, tgn);
	}
	taprotos = array[11] of ref JsRead->Obj;
	for(tpi := 0; tpi < 11; tpi++){
		tp2 := ref JsRead->Obj;
		tp2.nkind = OK_PLAIN;
		tp2.proto = taproto;
		setplain(tp2, "constructor",
			mknative(N_TA_INT8 + tpi));
		markhidden(tp2, "constructor");
		setplain(tp2, "@@toStringTag",
			mkstr(taname(TA_INT8 + tpi)));
		pfset(tp2, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
		taprotos[tpi] = tp2;
	}
	abufproto = ref JsRead->Obj;
	abufproto.nkind = OK_PLAIN;
	setplain(abufproto, "slice", mkn(N_ABUF_SLICE, "slice"));
	setplain(abufproto, "resize", mkn(N_ABUF_RESIZE, "resize"));
	setplain(abufproto, "transfer", mkn(N_ABUF_TRANSFER, "transfer"));
	setplain(abufproto, "transferToFixedLength", mkn(N_ABUF_TRANSFERFIXED, "transferToFixedLength"));
	setplain(abufproto, "transferToImmutable", mkn(N_ABUF_TRANSFERIMM, "transferToImmutable"));
	accm := ref JsRead->Obj;
	accm.nkind = OK_ACCESSOR;
	accm.gfn = mkn(N_ABUF_MAXLEN, "get maxByteLength");
	setplain(abufproto, "maxByteLength", mkobj(accm));
	accr := ref JsRead->Obj;
	accr.nkind = OK_ACCESSOR;
	accr.gfn = mkn(N_ABUF_RESIZABLE, "get resizable");
	setplain(abufproto, "resizable", mkobj(accr));
	accd := ref JsRead->Obj;
	accd.nkind = OK_ACCESSOR;
	accd.gfn = mkn(N_ABUF_DETACHED, "get detached");
	setplain(abufproto, "detached", mkobj(accd));
	nat("get byteLength", N_ABUF_GETLEN);
	acc := ref JsRead->Obj;
	acc.nkind = OK_ACCESSOR;
	acc.gfn = mkn(N_ABUF_GETLEN, "get byteLength");
	setplain(abufproto, "byteLength", mkobj(acc));
	boolproto = ref JsRead->Obj;
	boolproto.nkind = OK_PLAIN;
	setplain(boolproto, "toString", mkn(N_TOSTRING, "toString"));
	setplain(boolproto, "valueOf", mkn(N_VALUEOF, "valueOf"));
	setplain(boolproto, "constructor", mkn(N_BOOLEAN, "constructor"));
	setplain(boolproto, "hasOwnProperty", mkn(N_HASOWN, "hasOwnProperty"));
	numproto = ref JsRead->Obj;
	numproto.nkind = OK_PLAIN;
	setplain(numproto, "toString", mkn(N_NUM_TOSTRING, "toString"));
	setplain(numproto, "valueOf", mkn(N_VALUEOF, "valueOf"));
	setplain(numproto, "constructor", mkn(N_NUMBER, "constructor"));
	setplain(numproto, "hasOwnProperty", mkn(N_HASOWN, "hasOwnProperty"));
	setplain(numproto, "toFixed", mkn(N_NUM_TOFIXED, "toFixed"));
	setplain(numproto, "toExponential", mkn(N_NUM_TOEXP, "toExponential"));
	setplain(numproto, "toPrecision", mkn(N_NUM_TOPREC, "toPrecision"));
	strproto = ref JsRead->Obj;
	strproto.nkind = OK_STRPROTO;
	setplain(strproto, "constructor", mkn(N_STRING, "constructor"));
	setplain(strproto, "hasOwnProperty", mkn(N_HASOWN, "hasOwnProperty"));
	setplain(strproto, "isPrototypeOf", mkn(N_OBJ_ISPROTO, "isPrototypeOf"));
	setplain(strproto, "@@iterator", mkn(N_STR_ITER, "[Symbol.iterator]"));
	snames := array[] of {"trim", "trimStart", "trimEnd", "charAt",
		"charCodeAt", "indexOf", "lastIndexOf", "slice",
		"substring", "substr", "toUpperCase", "toLowerCase",
		"toLocaleLowerCase", "toLocaleUpperCase", "split",
		"includes", "startsWith", "endsWith", "repeat", "concat",
		"replace", "replaceAll", "padStart", "padEnd", "normalize",
		"search", "match", "matchAll", "codePointAt", "at"};
	sids := array[] of {N_TRIM, N_STR_TRIMSTART, N_STR_TRIMEND,
		N_STR_CHARAT, N_STR_CHARCODE, N_STR_INDEXOF,
		N_STR_LASTINDEXOF, N_STR_SLICE, N_STR_SUBSTRING,
		N_STR_SUBSTR, N_STR_UPPER, N_STR_LOWER, N_STR_LOCALEUP,
		N_STR_LOCALELOW, N_STR_SPLIT, N_STR_INCLUDES,
		N_STR_STARTS, N_STR_ENDS, N_STR_REPEAT, N_STR_CONCAT,
		N_STR_REPLACE, N_STR_REPLACEALL, N_STR_PADSTART,
		N_STR_PADEND, N_STR_NORMALIZE, N_STR_SEARCH, N_STR_MATCH,
		N_STR_MATCHALL, N_STR_CODEPOINT, N_STR_AT};
	for(si := 0; si < len snames; si++){
		setplain(strproto, snames[si], mkn(sids[si], snames[si]));
		markhidden(strproto, snames[si]);
	}
	setplain(strproto, "slice", mkn(N_STR_SLICE, "slice"));
	setplain(strproto, "substring", mkn(N_STR_SUBSTRING, "substring"));
	setplain(strproto, "substr", mkn(N_STR_SUBSTR, "substr"));
	setplain(strproto, "charAt", mkn(N_STR_CHARAT, "charAt"));
	setplain(strproto, "charCodeAt", mkn(N_STR_CHARCODE, "charCodeAt"));
	setplain(strproto, "indexOf", mkn(N_STR_INDEXOF, "indexOf"));
	setplain(strproto, "lastIndexOf", mkn(N_STR_LASTINDEXOF, "lastIndexOf"));
	setplain(strproto, "includes", mkn(N_STR_INCLUDES, "includes"));
	setplain(strproto, "startsWith", mkn(N_STR_STARTS, "startsWith"));
	setplain(strproto, "endsWith", mkn(N_STR_ENDS, "endsWith"));
	setplain(strproto, "toUpperCase", mkn(N_STR_UPPER, "toUpperCase"));
	setplain(strproto, "toLowerCase", mkn(N_STR_LOWER, "toLowerCase"));
	setplain(strproto, "trim", mkn(N_TRIM, "trim"));
	setplain(strproto, "trimStart", mkn(N_STR_TRIMSTART, "trimStart"));
	setplain(strproto, "trimEnd", mkn(N_STR_TRIMEND, "trimEnd"));
	setplain(strproto, "split", mkn(N_STR_SPLIT, "split"));
	setplain(strproto, "concat", mkn(N_STR_CONCAT, "concat"));
	setplain(strproto, "repeat", mkn(N_STR_REPEAT, "repeat"));
	setplain(strproto, "replace", mkn(N_STR_REPLACE, "replace"));
	setplain(strproto, "replaceAll", mkn(N_STR_REPLACEALL, "replaceAll"));
	setplain(strproto, "padStart", mkn(N_STR_PADSTART, "padStart"));
	setplain(strproto, "padEnd", mkn(N_STR_PADEND, "padEnd"));
	setplain(strproto, "anchor", mkn(N_STR_ANCHOR, "anchor"));
	setplain(strproto, "big", mkn(N_STR_BIG, "big"));
	setplain(strproto, "blink", mkn(N_STR_BLINK, "blink"));
	setplain(strproto, "bold", mkn(N_STR_BOLD, "bold"));
	setplain(strproto, "fixed", mkn(N_STR_FIXED, "fixed"));
	setplain(strproto, "fontcolor", mkn(N_STR_FONTCOLOR, "fontcolor"));
	setplain(strproto, "fontsize", mkn(N_STR_FONTSIZE, "fontsize"));
	setplain(strproto, "italics", mkn(N_STR_ITALICS, "italics"));
	setplain(strproto, "link", mkn(N_STR_LINK, "link"));
	setplain(strproto, "small", mkn(N_STR_SMALL, "small"));
	setplain(strproto, "strike", mkn(N_STR_STRIKE, "strike"));
	setplain(strproto, "sub", mkn(N_STR_SUB, "sub"));
	setplain(strproto, "sup", mkn(N_STR_SUP, "sup"));
	setplain(strproto, "toString", mkn(N_STR_TOSTRING, "toString"));
	setplain(strproto, "valueOf", mkn(N_STR_TOSTRING, "valueOf"));
	dateproto = ref JsRead->Obj;
	dateproto.nkind = OK_PLAIN;
	setplain(dateproto, "getTime", mkn(N_DATE_GETTIME, "getTime"));
	setplain(dateproto, "valueOf", mkn(N_DATE_GETTIME, "valueOf"));
	setplain(dateproto, "getFullYear", mkn(N_DATE_YEAR, "getFullYear"));
	setplain(dateproto, "getMonth", mkn(N_DATE_MONTH, "getMonth"));
	setplain(dateproto, "getDate", mkn(N_DATE_DAY, "getDate"));
	setplain(dateproto, "getDay", mkn(N_DATE_WEEKDAY, "getDay"));
	setplain(dateproto, "getHours", mkn(N_DATE_HOURS, "getHours"));
	setplain(dateproto, "getMinutes", mkn(N_DATE_MINS, "getMinutes"));
	setplain(dateproto, "getSeconds", mkn(N_DATE_SECS, "getSeconds"));
	setplain(dateproto, "getMilliseconds", mkn(N_DATE_MS, "getMilliseconds"));
	setplain(dateproto, "getTimezoneOffset", mkn(N_DATE_TZOFF, "getTimezoneOffset"));
	setplain(dateproto, "getYear", mkn(N_DATE_GETYEAR, "getYear"));
	setplain(dateproto, "setTime", mkn(N_DATE_SETTIME, "setTime"));
	setplain(dateproto, "toString", mkn(N_TOSTRING, "toString"));
	setplain(dateproto, "toISOString", mkn(N_DATE_ISO, "toISOString"));
	setplain(dateproto, "toTemporalInstant",
		mkn(N_DATE_TOTEMPORALINSTANT, "toTemporalInstant"));
	pfset(dateproto, "toTemporalInstant", P_NONENUM, 1);
	setplain(dateproto, "toUTCString", mkn(N_DATE_UTCSTR, "toUTCString"));
	setplain(dateproto, "toGMTString", mkn(N_DATE_UTCSTR, "toGMTString"));
	setplain(dateproto, "toLocaleString", mkn(N_DATE_LOCALESTR, "toLocaleString"));
	setplain(dateproto, "setYear", mkn(N_DATE_SETYEAR, "setYear"));
	setplain(dateproto, "setFullYear", mkn(N_DATE_SETFULL, "setFullYear"));
	setplain(dateproto, "setMonth", mkn(N_DATE_SETMONTH, "setMonth"));
	setplain(dateproto, "setDate", mkn(N_DATE_SETDATE, "setDate"));
	setplain(dateproto, "setHours", mkn(N_DATE_SETHOURS, "setHours"));
	setplain(dateproto, "setMinutes", mkn(N_DATE_SETMINS, "setMinutes"));
	setplain(dateproto, "setSeconds", mkn(N_DATE_SETSECS, "setSeconds"));
	setplain(dateproto, "setMilliseconds", mkn(N_DATE_SETMS, "setMilliseconds"));
	setplain(dateproto, "getUTCFullYear", mkn(N_DATE_YEAR, "getUTCFullYear"));
	setplain(dateproto, "getUTCMonth", mkn(N_DATE_MONTH, "getUTCMonth"));
	setplain(dateproto, "getUTCDate", mkn(N_DATE_DAY, "getUTCDate"));
	setplain(dateproto, "getUTCDay", mkn(N_DATE_WEEKDAY, "getUTCDay"));
	setplain(dateproto, "getUTCHours", mkn(N_DATE_HOURS, "getUTCHours"));
	setplain(dateproto, "getUTCMinutes", mkn(N_DATE_MINS, "getUTCMinutes"));
	setplain(dateproto, "getUTCSeconds", mkn(N_DATE_SECS, "getUTCSeconds"));
	setplain(dateproto, "getUTCMilliseconds", mkn(N_DATE_MS, "getUTCMilliseconds"));
	setplain(dateproto, "setUTCFullYear", mkn(N_DATE_SETFULL, "setUTCFullYear"));
	setplain(dateproto, "setUTCMonth", mkn(N_DATE_SETMONTH, "setUTCMonth"));
	setplain(dateproto, "setUTCDate", mkn(N_DATE_SETDATE, "setUTCDate"));
	setplain(dateproto, "setUTCHours", mkn(N_DATE_SETHOURS, "setUTCHours"));
	setplain(dateproto, "setUTCMinutes", mkn(N_DATE_SETMINS, "setUTCMinutes"));
	setplain(dateproto, "setUTCSeconds", mkn(N_DATE_SETSECS, "setUTCSeconds"));
	setplain(dateproto, "setUTCMilliseconds", mkn(N_DATE_SETMS, "setUTCMilliseconds"));
	setplain(dateproto, "toDateString", mkn(N_DATE_DATESTR, "toDateString"));
	setplain(dateproto, "toTimeString", mkn(N_DATE_TIMESTR, "toTimeString"));
	setplain(dateproto, "toJSON", mkn(N_DATE_TOJSON, "toJSON"));
	pfset(dateproto, "toJSON", P_NONENUM, 1);
	setplain(dateproto, "toLocaleDateString", mkn(N_DATE_LOCALESTR, "toLocaleDateString"));
	setplain(dateproto, "toLocaleTimeString", mkn(N_DATE_LOCALESTR, "toLocaleTimeString"));
	setplain(dateproto, "@@toPrimitive",
		mkn(N_DATE_TOPRIM, "[Symbol.toPrimitive]"));
	setplain(dateproto, "constructor", mkn(N_DATE_CTOR, "constructor"));
	setplain(dateproto, "hasOwnProperty", mkn(N_HASOWN, "hasOwnProperty"));
	funcproto = ref JsRead->Obj;
	funcproto.nkind = OK_PLAIN;
	setplain(funcproto, "call", mkn(N_FUNC_CALL, "call"));
	setplain(funcproto, "apply", mkn(N_FUNC_APPLY, "apply"));
	setplain(funcproto, "bind", mkn(N_FUNC_BIND, "bind"));
	setplain(funcproto, "toString", mkn(N_TOSTRING, "toString"));
	setplain(funcproto, "constructor", mkn(N_FUNCTION, "constructor"));
	setplain(funcproto, "@@hasInstance", mknative(N_FUNC_HASINSTANCE));
		symproto = ref JsRead->Obj;
	symproto.nkind = OK_PLAIN;
	setplain(symproto, "toString", mkn(N_SYM_TOSTRING, "toString"));
	setplain(symproto, "@@toPrimitive", mkn(N_SYM_TOPRIM, "[Symbol.toPrimitive]"));
	pfset(symproto, "@@toPrimitive", P_NONENUM | P_NONWRITE, 1);
	setplain(symproto, "valueOf", mkn(N_SYM_VALUEOF, "valueOf"));
	setplain(symproto, "constructor", mkn(N_SYMBOL, "constructor"));
	accs := ref JsRead->Obj;
	accs.nkind = OK_ACCESSOR;
	accs.gfn = mkn(N_SYM_DESC, "get description");
	setplain(symproto, "description", mkobj(accs));
	nat("get description", N_SYM_DESC);
	namifyproto(mapproto);
	namifyproto(setproto);
	namifyproto(objproto);
	namifyproto(arrproto);
	namifyproto(funcproto);
	namifyproto(dateproto);
	namifyproto(promiseproto);
	namifyproto(dvproto);
	namifyproto(symproto);
	namifyproto(boolproto);
	namifyproto(numproto);
	setg(g, "Symbol", mknative(N_SYMBOL));
	sd := ref JsRead->Obj;
	sd.nkind = OK_SYMBOL;
	sd.boxed = "@@dispose";
	setplain(sd, "@@symdesc", mkstr("Symbol.dispose"));
	symdispose = mkobj(sd);
	sad := ref JsRead->Obj;
	sad.nkind = OK_SYMBOL;
	sad.boxed = "@@asyncDispose";
	setplain(sad, "@@symdesc", mkstr("Symbol.asyncDispose"));
	symadispose = mkobj(sad);

	superrproto = ref JsRead->Obj;
	superrproto.nkind = OK_PLAIN;
	setplain(superrproto, "name", mkstr("SuppressedError"));
	setplain(superrproto, "message", mkstr(""));
	setplain(superrproto, "@@toStringTag", mkstr("Error"));
	setg(g, "SuppressedError", mkn(N_SUPERR_CTOR, "SuppressedError"));
	supc := getnatprop(N_SUPERR_CTOR);
	setplain(supc, "prototype", mkobj(superrproto));

	dsproto = ref JsRead->Obj;
	dsproto.nkind = OK_PLAIN;
	setplain(dsproto, "use", mkn(N_DS_USE, "use"));
	setplain(dsproto, "adopt", mkn(N_DS_ADOPT, "adopt"));
	setplain(dsproto, "defer", mkn(N_DS_DEFER, "defer"));
	setplain(dsproto, "move", mkn(N_DS_MOVE, "move"));
	setplain(dsproto, "dispose", mkn(N_DS_DISPOSE, "dispose"));
	setplain(dsproto, "@@dispose", mkn(N_DS_DISPOSE, "[Symbol.dispose]"));
	setplain(dsproto, "constructor", mkn(N_DS_CTOR, "DisposableStack"));
	setplain(dsproto, "@@toStringTag", mkstr("DisposableStack"));
	pfset(dsproto, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	dsg := ref JsRead->Obj;
	dsg.nkind = OK_ACCESSOR;
	dsg.gfn = mkn(N_DS_DISPOSED, "get disposed");
	setplain(dsproto, "disposed", mkobj(dsg));
	setg(g, "DisposableStack", mkn(N_DS_CTOR, "DisposableStack"));
	dsc := getnatprop(N_DS_CTOR);
	setplain(dsc, "prototype", mkobj(dsproto));

	adsproto = ref JsRead->Obj;
	adsproto.nkind = OK_PLAIN;
	setplain(adsproto, "use", mkn(N_DS_USE, "use"));
	setplain(adsproto, "adopt", mkn(N_DS_ADOPT, "adopt"));
	setplain(adsproto, "defer", mkn(N_DS_DEFER, "defer"));
	setplain(adsproto, "move", mkn(N_DS_MOVE, "move"));
	setplain(adsproto, "disposeAsync", mkn(N_ADS_DISPOSEASYNC, "disposeAsync"));
	setplain(adsproto, "@@asyncDispose",
		mkn(N_ADS_DISPOSEASYNC, "[Symbol.asyncDispose]"));
	setplain(adsproto, "constructor", mkn(N_ADS_CTOR, "AsyncDisposableStack"));
	setplain(adsproto, "@@toStringTag", mkstr("AsyncDisposableStack"));
	pfset(adsproto, "@@toStringTag", P_NONENUM | P_NONWRITE, 1);
	adsg := ref JsRead->Obj;
	adsg.nkind = OK_ACCESSOR;
	adsg.gfn = mkn(N_DS_DISPOSED, "get disposed");
	setplain(adsproto, "disposed", mkobj(adsg));
	setg(g, "AsyncDisposableStack", mkn(N_ADS_CTOR, "AsyncDisposableStack"));
	adsc := getnatprop(N_ADS_CTOR);
	setplain(adsc, "prototype", mkobj(adsproto));
	symo := getnatprop(N_SYMBOL);
	setplain(symo, "iterator", wksym("@@iterator"));
	setplain(symo, "toPrimitive", wksym("@@toPrimitive"));
	setplain(symo, "toStringTag", wksym("@@toStringTag"));
	setplain(symo, "species", wksym("@@species"));
	setplain(symo, "match", wksym("@@match"));
	setplain(symo, "matchAll", wksym("@@matchAll"));
	setplain(symo, "replace", wksym("@@replace"));
	setplain(symo, "search", wksym("@@search"));
	setplain(symo, "split", wksym("@@split"));
	setplain(symo, "hasInstance", wksym("@@hasInstance"));
	setplain(symo, "isConcatSpreadable", wksym("@@isConcatSpreadable"));
	setplain(symo, "unscopables", wksym("@@unscopables"));
	setplain(symo, "asyncIterator", wksym("@@asyncIterator"));
	setg(g, "eval", mknative(N_EVAL));
	setg(g, "__directeval", mknative(N_DIRECTEVAL));
	setg(g, "__dynget", mknative(N_DYNGET));
	tdzobj := ref JsRead->Obj;
	tdzobj.nkind = OK_PLAIN;
	setg(g, "__tdz", mkobj(tdzobj));
	setg(g, "__dynset", mknative(N_DYNSET));
	setg(g, "__dyndef", mknative(N_DYNDEF));
	no := getnatprop(N_NUMBER);
	nconst := array[] of {"MAX_VALUE", "MIN_VALUE", "EPSILON",
		"MAX_SAFE_INTEGER", "MIN_SAFE_INTEGER", "POSITIVE_INFINITY",
		"NEGATIVE_INFINITY", "NaN"};
	setplain(no, "MAX_VALUE", mkreal(1.7976931348623157e308));
	setplain(no, "MIN_VALUE", mkreal(5e-324));
	setplain(no, "EPSILON", mkreal(2.220446049250313e-16));
	setplain(no, "MAX_SAFE_INTEGER", mkreal(9007199254740991.0));
	setplain(no, "MIN_SAFE_INTEGER", mkreal(-9007199254740991.0));
	setplain(no, "POSITIVE_INFINITY", mkreal(infval()));
	setplain(no, "NEGATIVE_INFINITY", mkreal(-infval()));
	setplain(no, "NaN", mkreal(nanval()));
	for(nci := 0; nci < len nconst; nci++)
		pfset(no, nconst[nci], P_NONENUM | P_NONWRITE |
			P_NONCONF, 1);
	setplain(no, "isNaN", mkn(N_NUM_ISNAN, "isNaN"));
	setplain(no, "isFinite", mkn(N_NUM_ISFINITE, "isFinite"));
	setplain(no, "isInteger", mkn(N_NUM_ISINTEGER, "isInteger"));
	setplain(no, "isSafeInteger", mkn(N_NUM_ISSAFE, "isSafeInteger"));
	pfset(no, "isInteger", P_NONENUM, 1);
	pfset(no, "isSafeInteger", P_NONENUM, 1);
	setplain(no, "parseInt", mkn(N_PARSEINT, "parseInt"));
	setplain(no, "parseFloat", mkn(N_PARSEFLOAT, "parseFloat"));
	so := getnatprop(N_STRING);
	setplain(so, "fromCharCode", mkn(N_STR_FROMCHAR, "fromCharCode"));
	setg(g, "Number", mknative(N_NUMBER));
	setg(g, "fetch", mknative(N_FETCH));
	cobj := ref JsRead->Obj;
	cobj.nkind = OK_PLAIN;
	setplain(cobj, "log", mkn(N_LOG, "log"));
	setplain(cobj, "warn", mkn(N_LOG, "warn"));
	setplain(cobj, "error", mkn(N_LOG, "error"));
	setg(g, "console", mkobj(cobj));
	matho := ref JsRead->Obj;
	matho.nkind = OK_PLAIN;
	setplain(matho, "abs", mkn(N_MATH_ABS, "abs"));
	setplain(matho, "floor", mkn(N_MATH_FLOOR, "floor"));
	setplain(matho, "ceil", mkn(N_MATH_CEIL, "ceil"));
	setplain(matho, "round", mkn(N_MATH_ROUND, "round"));
	setplain(matho, "max", mkn(N_MATH_MAX, "max"));
	setplain(matho, "min", mkn(N_MATH_MIN, "min"));
	setplain(matho, "sqrt", mkn(N_MATH_SQRT, "sqrt"));
	setplain(matho, "pow", mkn(N_MATH_POW, "pow"));
	setplain(matho, "sin", mkn(N_MATH_SIN, "sin"));
	setplain(matho, "cos", mkn(N_MATH_COS, "cos"));
	setplain(matho, "tan", mkn(N_MATH_TAN, "tan"));
	setplain(matho, "asin", mkn(N_MATH_ASIN, "asin"));
	setplain(matho, "acos", mkn(N_MATH_ACOS, "acos"));
	setplain(matho, "atan", mkn(N_MATH_ATAN, "atan"));
	setplain(matho, "atan2", mkn(N_MATH_ATAN2, "atan2"));
	setplain(matho, "exp", mkn(N_MATH_EXP, "exp"));
	setplain(matho, "log", mkn(N_MATH_LOG, "log"));
	setplain(matho, "log2", mkn(N_MATH_LOG2, "log2"));
	setplain(matho, "log10", mkn(N_MATH_LOG10, "log10"));
	setplain(matho, "cbrt", mkn(N_MATH_CBRT, "cbrt"));
	setplain(matho, "hypot", mkn(N_MATH_HYPOT, "hypot"));
	setplain(matho, "trunc", mkn(N_MATH_TRUNC, "trunc"));
	setplain(matho, "sign", mkn(N_MATH_SIGN, "sign"));
	setplain(matho, "clz32", mkn(N_MATH_CLZ32, "clz32"));
	setplain(matho, "imul", mkn(N_MATH_IMUL, "imul"));
	setplain(matho, "expm1", mkn(N_MATH_EXPM1, "expm1"));
	setplain(matho, "log1p", mkn(N_MATH_LOG1P, "log1p"));
	setplain(matho, "sinh", mkn(N_MATH_SINH, "sinh"));
	setplain(matho, "cosh", mkn(N_MATH_COSH, "cosh"));
	setplain(matho, "tanh", mkn(N_MATH_TANH, "tanh"));
	setplain(matho, "asinh", mkn(N_MATH_ASINH, "asinh"));
	setplain(matho, "acosh", mkn(N_MATH_ACOSH, "acosh"));
	setplain(matho, "atanh", mkn(N_MATH_ATANH, "atanh"));
	setplain(matho, "fround", mkn(N_MATH_FROUND, "fround"));
	setplain(matho, "sumPrecise", mkn(N_MATH_SUMPRECISE, "sumPrecise"));
	setplain(matho, "random", mkn(N_MATH_RANDOM, "random"));
	setplain(matho, "f16round", mkn(N_MATH_F16ROUND, "f16round"));
	pfset(matho, "f16round", P_NONENUM, 1);
	setplain(matho, "E", mkreal(2.718281828459045));
	setplain(matho, "LN2", mkreal(0.6931471805599453));
	setplain(matho, "LN10", mkreal(2.302585092994046));
	setplain(matho, "LOG2E", mkreal(1.4426950408889634));
	setplain(matho, "LOG10E", mkreal(0.4342944819032518));
	setplain(matho, "PI", mkreal(3.141592653589793));
	setplain(matho, "SQRT1_2", mkreal(0.7071067811865476));
	setplain(matho, "SQRT2", mkreal(1.4142135623730951));
	mathconsts := array[] of {"E", "LN2", "LN10", "LOG2E", "LOG10E",
		"PI", "SQRT1_2", "SQRT2"};
	for(mci := 0; mci < len mathconsts; mci++)
		pfset(matho, mathconsts[mci],
			P_NONENUM | P_NONWRITE | P_NONCONF, 1);
	setplain(matho, "@@toStringTag", mkstr("Math"));
	setg(g, "Math", mkobj(matho));
	jso := ref JsRead->Obj;
	jso.nkind = OK_PLAIN;

	setplain(jso, "parse", mkn(N_JSON_PARSE, "parse"));
	setplain(jso, "stringify", mkn(N_JSON_STRINGIFY, "stringify"));
	setplain(jso, "rawJSON", mkn(N_JSON_RAWJSON, "rawJSON"));
	setplain(jso, "isRawJSON", mkn(N_JSON_ISRAWJSON, "isRawJSON"));
	setplain(jso, "@@toStringTag", mkstr("JSON"));
	setg(g, "JSON", mkobj(jso));
	setg(g, "Object", mknative(N_OBJECT_CTOR));
	setg(g, "Array", mknative(N_ARRAY_CTOR));
	setg(g, "isNaN", mknative(N_ISNAN));
	setg(g, "undefined", mkundef());
	setg(g, "Infinity", mkreal(infval()));
	setg(g, "NaN", mkreal(nanval()));
	setg(g, "Date", mknative(N_DATE_CTOR));
	setg(g, "parseInt", mknative(N_PARSEINT));
	setg(g, "isFinite", mknative(N_GISFINITE));
	setg(g, "isNaN", mknative(N_GISNAN));
	setg(g, "encodeURI", mknative(N_ENCODEURI));
	setg(g, "encodeURIComponent", mknative(N_ENCODECOMP));
	setg(g, "decodeURI", mknative(N_DECODEURI));
	setg(g, "decodeURIComponent", mknative(N_DECODECOMP));
	setg(g, "escape", mknative(N_ESCAPE));
	setg(g, "unescape", mknative(N_UNESCAPE));
	setg(g, "parseFloat", mknative(N_PARSEFLOAT));
	setg(g, "Test262Error", mknative(N_ERROR_CTOR));
	ec := getnatprop(N_ERROR);
	setplain(ec, "isError", mkn(N_ERROR_ISERROR, "isError"));
	setplain(ec, "prototype", mkobj(errprotos[E_ERROR]));
	setplain(errorproto, "constructor", mkn(N_ERROR, "Error"));
	setg(g, "TypeError", mknative(N_TYPEERROR));
	setg(g, "RangeError", mknative(N_RANGEERROR));
	setg(g, "ReferenceError", mknative(N_REFERROR));
	setg(g, "SyntaxError", mknative(N_SYNTAXERROR));
	setg(g, "EvalError", mknative(N_EVALERROR));
	setg(g, "URIError", mknative(N_URIERROR));
	setplain(getnatprop(N_TYPEERROR), "prototype",
		mkobj(errprotos[E_TYPE]));
	setplain(getnatprop(N_RANGEERROR), "prototype",
		mkobj(errprotos[E_RANGE]));
	setplain(getnatprop(N_REFERROR), "prototype",
		mkobj(errprotos[E_REF]));
	setplain(getnatprop(N_SYNTAXERROR), "prototype",
		mkobj(errprotos[E_SYNTAX]));
	setplain(getnatprop(N_EVALERROR), "prototype",
		mkobj(errprotos[E_EVAL]));
	setplain(getnatprop(N_URIERROR), "prototype",
		mkobj(errprotos[E_URI]));
	setg(g, "Error", mknative(N_ERROR));
	setg(g, "TypeError", mknative(N_TYPEERROR));
	setg(g, "RangeError", mknative(N_RANGEERROR));
	setg(g, "ReferenceError", mknative(N_REFERROR));
	setg(g, "SyntaxError", mknative(N_SYNTAXERROR));
	setg(g, "EvalError", mknative(N_EVALERROR));
	setg(g, "URIError", mknative(N_URIERROR));
	setg(g, "$ERROR", mknative(N_ABORT));
	setg(g, "__abort", mknative(N_ABORT));
	setg(g, "$DONOTEVALUATE", mknative(N_DONOTEVAL));
	# after every global exists, give its native a real .name (the
	# prototype "constructor" links may have stamped one earlier)
	for(gi := 0; gi < g.n; gi++)
		if(g.vals[gi].tag == VNATIVE){
			natname[g.vals[gi].b] = g.names[gi];
			natlen[g.vals[gi].b] = arityof(g.names[gi]);
		}
	# built-in properties are non-enumerable
	hideall(objproto); hideall(arrproto); hideall(strproto);
	hideall(numproto); hideall(boolproto); hideall(funcproto);
	hideall(dateproto); hideall(regexproto); hideall(mapproto);
	hideall(setproto); hideall(promiseproto); hideall(iterproto);
	hideall(symproto); hideall(taproto); hideall(abufproto);
	hideall(sabproto); hideall(dvproto);
	for(hi := 0; hi < len tdpro; hi++)
		hideall(tdpro[hi]);
	for(hi = 0; hi < len intlpro; hi++)
		hideall(intlpro[hi]);
	for(gi = 0; gi < g.n; gi++)
		if(g.vals[gi].tag == JsRead->VOBJ &&
		   g.vals[gi].o.nkind == OK_PLAIN)
			hideall(g.vals[gi].o);
	timerch = chan[8] of ref Task;
	evch = chan[8] of ref Task;
	fetchch = chan[8] of ref Task;

	if(argv != nil && hd argv == "-t"){
		trace = 1;
		argv = tl argv;
	}
	webaddr := "";
	if(argv != nil){
		webaddr = hd argv;
		argv = tl argv;
	}
	if(argv != nil)
		webbase = hd argv;

	if(domaddr != ""){
		doc := ref JsRead->Obj;
		doc.nkind = OK_DOC;
		setg(g, "document", mkobj(doc));
		c0 := sys->create(domroot, Sys->OREAD, Sys->DMDIR|8r777);
		(fd, c) := sys->dial(domaddr, nil);
		if(fd < 0){
			sys->print("jsvm: dial %s: %r\n", domaddr);
			return;
		}
		if(sys->mount(c.dfd, nil, domroot, Sys->MREPL|Sys->MCREATE, "") < 0){
			sys->print("jsvm: mount %s: %r\n", domroot);
			return;
		}
		live = 1;
	}
	if(webaddr != ""){
		sys->create("/n/web", Sys->OREAD, Sys->DMDIR|8r777);
		(wfd, wc) := sys->dial(webaddr, nil);
		if(wfd < 0)
			sys->print("jsvm: web dial %s: %r\n", webaddr);
		else if(sys->mount(wc.dfd, nil, "/n/web", Sys->MREPL, "") < 0)
			sys->print("jsvm: web mount: %r\n");
	}

	# uncaught JS exceptions end the program with a "test:" line, so a
	# failed test is a normal exit with a marker (and emu shuts down)
	{
		v: JsRead->V;
		if(rootm != nil){
			rsi := registerroot(rootm);
			re := rootenv(rootm);
			run(g, rr, root.f, nil, mkbool(1), re);
			v = run(g, rr, root.f, nil, mkundef(), re);
			if(rsi >= 0){
				fillmodule(rsi, re);
				modloading[rsi] = 0;
				moddone[rsi] = 1;
			}
		}else
			v = run(g, rr, root.f, nil, mkundef(), nil);
		if(!quiet && (v.tag == JsRead->VINT || v.tag == JsRead->VREAL ||
		   v.tag == JsRead->VSTR || v.tag == JsRead->VBOOL))
			printv(v);
		for(;;){
			runjobs(g, rr);
			if(!live && pending == 0 && jobs == nil)
				break;
			t: ref Task;
			alt {
			t = <-timerch =>
				pending--;
				applycb(g, rr, t.cb);
			t = <-evch =>
				if(trace)
					sys->print("loop got event\n");
				applycb(g, rr, t.cb);
			t = <-fetchch =>
				pending--;
				if(t.bad)
					rejectp(t.p, t.v);
				else
					resolvep(t.p, t.v);
			}
		}
	} exception e {
	* =>
		if(throwval.tag != JsRead->VUNDEF){
			sys->print("test: uncaught %s\n", strval(throwval));
			throwval.tag = JsRead->VUNDEF;
		}else
			sys->print("test: failed at %s pc %d\n",
				meta->opname(curop), curpc);
		return;
	}
}
