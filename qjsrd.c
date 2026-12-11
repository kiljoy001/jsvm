/*
 * qjsrd - read a QuickJS bytecode blob and print the reader's trace.
 *
 * Built with -DDUMP_READ_OBJECT, so quickjs.c narrates every tag and
 * field as it decodes. This is the oracle for the Limbo reader.
 */
#include <stdio.h>
#include <stdlib.h>
#include "quickjs.h"

int
main(int argc, char **argv)
{
    FILE *f;
    long n;
    uint8_t *buf;
    JSRuntime *rt;
    JSContext *ctx;
    JSValue v;

    if(argc < 2){
        fprintf(stderr, "usage: qjsrd file.bc\n");
        return 2;
    }
    f = fopen(argv[1], "rb");
    if(f == NULL){
        perror(argv[1]);
        return 1;
    }
    fseek(f, 0, SEEK_END);
    n = ftell(f);
    fseek(f, 0, SEEK_SET);
    buf = malloc(n);
    if(buf == NULL || fread(buf, 1, n, f) != (size_t)n){
        fprintf(stderr, "qjsrd: read\n");
        return 1;
    }
    fclose(f);

    rt = JS_NewRuntime();
    ctx = JS_NewContext(rt);
    v = JS_ReadObject(ctx, buf, n, JS_READ_OBJ_BYTECODE);
    if(JS_IsException(v)){
        JSValue e = JS_GetException(ctx);
        const char *s = JS_ToCString(ctx, e);
        fprintf(stderr, "qjsrd: %s\n", s ? s : "(no message)");
        return 1;
    }
    printf("qjsrd: read %ld bytes ok, type %d\n", n,
        JS_VALUE_GET_TAG(v));
    JS_FreeValue(ctx, v);
    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);
    free(buf);
    return 0;
}
