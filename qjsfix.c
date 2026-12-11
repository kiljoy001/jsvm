/*
 * qjsfix - write one blob per value kind, so the Limbo reader can be
 * tested against every BC_TAG, not just the ones a script's cpool has.
 *
 *	 qjsfix outdir
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "quickjs.h"

static int
writeblob(JSContext *ctx, const char *dir, const char *name, JSValue v, int flags)
{
    size_t len;
    uint8_t *buf;
    char path[512];
    FILE *f;

    buf = JS_WriteObject(ctx, &len, v, flags);
    if(buf == NULL){
        JSValue e = JS_GetException(ctx);
        const char *s = JS_ToCString(ctx, e);
        fprintf(stderr, "qjsfix: %s: %s\n", name, s ? s : "?");
        JS_FreeCString(ctx, s);
        JS_FreeValue(ctx, e);
        return -1;
    }
    snprintf(path, sizeof path, "%s/%s.bc", dir, name);
    f = fopen(path, "wb");
    if(f == NULL){
        perror(path);
        return -1;
    }
    fwrite(buf, 1, len, f);
    fclose(f);
    printf("%-12s %4zu bytes\n", name, len);
    js_free(ctx, buf);
    return 0;
}

static JSValue
eval(JSContext *ctx, const char *src)
{
    JSValue v = JS_Eval(ctx, src, strlen(src), "<fix>",
        JS_EVAL_TYPE_GLOBAL);
    if(JS_IsException(v)){
        JSValue e = JS_GetException(ctx);
        const char *s = JS_ToCString(ctx, e);
        fprintf(stderr, "qjsfix: eval %s: %s\n", src, s ? s : "?");
        JS_FreeCString(ctx, s);
        JS_FreeValue(ctx, e);
        return JS_UNDEFINED;
    }
    return v;
}

int
main(int argc, char **argv)
{
    JSRuntime *rt;
    JSContext *ctx;
    JSValue v;
    int flags = JS_WRITE_OBJ_REFERENCE | JS_WRITE_OBJ_SAB;

    if(argc < 2){
        fprintf(stderr, "usage: qjsfix outdir\n");
        return 2;
    }

    rt = JS_NewRuntime();
    ctx = JS_NewContext(rt);

    v = eval(ctx, "({a: 1, b: 'two', c: [3, 4]})");
    writeblob(ctx, argv[1], "object", v, flags);
    JS_FreeValue(ctx, v);

    v = eval(ctx, "[1, 'x', true, null]");
    writeblob(ctx, argv[1], "array", v, flags);
    JS_FreeValue(ctx, v);

    v = eval(ctx, "new Uint8Array([1, 2, 255])");
    writeblob(ctx, argv[1], "typedarray", v, flags);
    JS_FreeValue(ctx, v);

    v = eval(ctx, "new ArrayBuffer(6)");
    writeblob(ctx, argv[1], "buffer", v, flags);
    JS_FreeValue(ctx, v);

    v = eval(ctx, "new SharedArrayBuffer(8)");
    if(!JS_IsException(v))
        writeblob(ctx, argv[1], "sab", v, flags);
    JS_FreeValue(ctx, v);
    JS_GetException(ctx);

    v = eval(ctx, "new Date(1700000000000)");
    writeblob(ctx, argv[1], "date", v, flags);
    JS_FreeValue(ctx, v);

    v = eval(ctx, "12345678901234567890n");
    writeblob(ctx, argv[1], "bigint", v, flags);
    JS_FreeValue(ctx, v);

    v = eval(ctx, "new String('boxed')");
    writeblob(ctx, argv[1], "boxed", v, flags);
    JS_FreeValue(ctx, v);

    /* a cycle: needs JS_WRITE_OBJ_REFERENCE */
    v = eval(ctx, "(function(){var o={n:1}; o.self=o; o.b=[o]; return o;})()");
    writeblob(ctx, argv[1], "cycle", v, flags);
    JS_FreeValue(ctx, v);

    /* double and int32 */
    v = eval(ctx, "1.5");
    writeblob(ctx, argv[1], "double", v, flags);
    JS_FreeValue(ctx, v);

    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);
    return 0;
}
