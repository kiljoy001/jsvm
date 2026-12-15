/*
 * qjsbc - compile a script with QuickJS and write the bytecode blob.
 *
 *	 qjsbc in.js out.bc [-m] [-r]
 *
 * -r writes with JS_WRITE_OBJ_REFERENCE, so constant objects that share
 * or cycle are encoded as references (the reader has to handle them).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "quickjs.h"

/*
 * Compile-time loader. Imports are linked by jsvm from the bytecode bundle,
 * so the compiler only needs a placeholder module; loading the real file here
 * would recurse forever on a self-import or a cycle.
 */
static JSModuleDef *empty_mod;
static JSValue empty_mod_val = { { 0 }, JS_TAG_UNDEFINED };

static JSModuleDef *
file_module_loader(JSContext *ctx, const char *name, void *opaque)
{
    JSValue v;

    (void)name; (void)opaque;
    if(empty_mod)
        return empty_mod;
    v = JS_Eval(ctx, "", 0, "<empty module>",
                JS_EVAL_TYPE_MODULE | JS_EVAL_FLAG_COMPILE_ONLY);
    if(JS_IsException(v))
        return NULL;
    empty_mod_val = v;
    empty_mod = JS_VALUE_GET_PTR(v);
    return empty_mod;
}

static void
free_loader_modules(JSContext *ctx)
{
    if(!JS_IsUndefined(empty_mod_val)){
        JS_FreeValue(ctx, empty_mod_val);
        empty_mod_val = JS_UNDEFINED;
        empty_mod = NULL;
    }
}

/* resolve "x.js" relative to the importer, leave explicit paths alone */
static char *
file_module_normalize(JSContext *ctx, const char *base, const char *name,
                      void *opaque)
{
    char *buf;
    const char *slash;
    size_t n;

    (void)ctx; (void)opaque;
    if(name[0] == '/')
        return js_strdup(ctx, name);
    slash = strrchr(base, '/');
    if(!slash)
        return js_strdup(ctx, name);
    n = (size_t)(slash - base) + 1 + strlen(name) + 1;
    buf = malloc(n);
    if(!buf)
        return NULL;
    snprintf(buf, n, "%.*s/%s", (int)(slash - base), base, name);
    return buf;
}

static void
dump_exception(JSContext *ctx)
{
    JSValue e = JS_GetException(ctx);
    const char *s = JS_ToCString(ctx, e);
    fprintf(stderr, "qjsbc: %s\n", s ? s : "(no message)");
    JS_FreeCString(ctx, s);
    JS_FreeValue(ctx, e);
}

int
main(int argc, char **argv)
{
    FILE *f;
    long n;
    char *src;
    int flags, etype;
    size_t blen;
    uint8_t *buf;
    JSRuntime *rt;
    JSContext *ctx;
    JSValue v;

    if(argc < 3){
        fprintf(stderr, "usage: qjsbc in.js out.bc [-r]\n");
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
    src = malloc(n + 1);
    if(src == NULL || fread(src, 1, n, f) != (size_t)n){
        fprintf(stderr, "qjsbc: read %s\n", argv[1]);
        return 1;
    }
    fclose(f);
    src[n] = 0;

    etype = JS_EVAL_TYPE_GLOBAL;
    flags = JS_WRITE_OBJ_BYTECODE;
    for(int i = 3; i < argc; i++){
        if(strcmp(argv[i], "-m") == 0)
            etype = JS_EVAL_TYPE_MODULE;
        else if(strcmp(argv[i], "-r") == 0)
            flags |= JS_WRITE_OBJ_REFERENCE;
    }

    rt = JS_NewRuntime();
    JS_SetModuleLoaderFunc(rt, file_module_normalize, file_module_loader, NULL);
    ctx = JS_NewContext(rt);
    v = JS_Eval(ctx, src, n, argv[1], etype | JS_EVAL_FLAG_COMPILE_ONLY);
    if(JS_IsException(v)){
        dump_exception(ctx);
        return 1;
    }

    buf = JS_WriteObject(ctx, &blen, v, flags);
    if(buf == NULL){
        dump_exception(ctx);
        return 1;
    }

    f = fopen(argv[2], "wb");
    if(f == NULL){
        perror(argv[2]);
        return 1;
    }
    if(fwrite(buf, 1, blen, f) != blen){
        fprintf(stderr, "qjsbc: write %s\n", argv[2]);
        return 1;
    }
    fclose(f);
    printf("qjsbc: %s: %ld bytes of source -> %zu bytes of bytecode\n",
        argv[1], n, blen);
    js_free(ctx, buf);
    JS_FreeValue(ctx, v);
    free_loader_modules(ctx);
    JS_FreeContext(ctx);
    JS_FreeRuntime(rt);
    free(src);
    return 0;
}
