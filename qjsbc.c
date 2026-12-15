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

static int
pp_idstart(int c)
{
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
        c == '_' || c == '$' || c >= 0x80;
}

static int
pp_idpart(int c)
{
    return pp_idstart(c) || (c >= '0' && c <= '9');
}

static int
pp_hex(int c)
{
    return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') ||
        (c >= 'A' && c <= 'F');
}

/* consume a JS Unicode escape \uXXXX or \u{...} at p, return end or -1 */
static long
pp_uescape(const char *s, long n, long p)
{
    long q;
    if(p + 1 >= n || s[p] != '\\' || s[p + 1] != 'u')
        return -1;
    q = p + 2;
    if(q < n && s[q] == '{'){
        q++;
        long h = q;
        while(q < n && pp_hex((unsigned char)s[q]))
            q++;
        if(q == h || q - h > 6 || q >= n || s[q] != '}')
            return -1;
        return q + 1;
    }
    for(int i = 0; i < 4; i++, q++)
        if(q >= n || !pp_hex((unsigned char)s[q]))
            return -1;
    return q;
}

static void
pp_app(char **buf, size_t *len, size_t *cap, const char *s, size_t n)
{
    if(*len + n + 1 > *cap){
        size_t nc = *cap ? *cap : 1024;
        while(nc < *len + n + 1)
            nc *= 2;
        *buf = realloc(*buf, nc);
        if(!*buf)
            exit(1);
        *cap = nc;
    }
    memcpy(*buf + *len, s, n);
    *len += n;
    (*buf)[*len] = 0;
}

static int
pp_word(const char *s, long n, const char *w)
{
    return (long)strlen(w) == n && memcmp(s, w, n) == 0;
}

static int
pp_regex_keyword(const char *s, long n)
{
    static const char *kw[] = {
        "return", "throw", "case", "delete", "void", "typeof",
        "new", "in", "of", "instanceof", "do", "else", "yield",
        "await", "void", NULL
    };
    int i;
    for(i = 0; kw[i]; i++)
        if(pp_word(s, n, kw[i]))
            return 1;
    return 0;
}

static char *
preprocess_accessors(const char *src, long n, long *outlen)
{
    char *out = NULL;
    size_t olen = 0, cap = 0;
    long i = 0;
    int acc = 0;
    int regex_ok = 1;
    char prev_sig = 0;
    char prev_word[64] = "";
    char prev_pre_sig = 0;
    long prev_word_out = 0;
    int have_prev_word = 0;

    while(i < n){
        char c = src[i];
        if(c == ' ' || c == '\t' || c == '\r' || c == '\n' ||
           c == '\f' || c == '\v'){
            long j = i + 1;
            while(j < n && (src[j] == ' ' || src[j] == '\t' ||
                  src[j] == '\r' || src[j] == '\n' ||
                  src[j] == '\f' || src[j] == '\v'))
                j++;
            pp_app(&out, &olen, &cap, src + i, j - i);
            i = j;
            continue;
        }
        if(c == '/' && i + 1 < n && src[i + 1] == '/'){
            long j = i + 2;
            while(j < n && src[j] != '\n' && src[j] != '\r')
                j++;
            pp_app(&out, &olen, &cap, src + i, j - i);
            i = j;
            continue;
        }
        if(c == '/' && i + 1 < n && src[i + 1] == '*'){
            long j = i + 2;
            while(j + 1 < n && !(src[j] == '*' && src[j + 1] == '/'))
                j++;
            if(j + 1 < n)
                j += 2;
            else
                j = n;
            pp_app(&out, &olen, &cap, src + i, j - i);
            i = j;
            continue;
        }
        if(c == '\'' || c == '"'){
            long j = i + 1;
            while(j < n){
                if(src[j] == '\\' && j + 1 < n){
                    j += 2;
                    continue;
                }
                if(src[j] == c){
                    j++;
                    break;
                }
                if(src[j] == '\n' || src[j] == '\r')
                    break;
                j++;
            }
            pp_app(&out, &olen, &cap, src + i, j - i);
            i = j;
            have_prev_word = 0;
            prev_sig = 's';
            regex_ok = 0;
            continue;
        }
        if(c == '`'){
            long j = i + 1;
            while(j < n){
                if(src[j] == '\\' && j + 1 < n){
                    j += 2;
                    continue;
                }
                if(src[j] == '`'){
                    j++;
                    break;
                }
                j++;
            }
            pp_app(&out, &olen, &cap, src + i, j - i);
            i = j;
            have_prev_word = 0;
            prev_sig = 's';
            regex_ok = 0;
            continue;
        }
        if(c == '/' && regex_ok){
            long j = i + 1;
            int incls = 0, closed = 0;
            while(j < n){
                char d = src[j];
                if(d == '\\' && j + 1 < n){
                    j += 2;
                    continue;
                }
                if(d == '[')
                    incls = 1;
                else if(d == ']')
                    incls = 0;
                else if(d == '/' && incls == 0){
                    j++;
                    closed = 1;
                    break;
                }else if(d == '\n' || d == '\r')
                    break;
                j++;
            }
            if(closed){
                while(j < n && pp_idpart((unsigned char)src[j]))
                    j++;
                pp_app(&out, &olen, &cap, src + i, j - i);
                i = j;
                have_prev_word = 0;
                prev_sig = 'r';
                regex_ok = 0;
                continue;
            }
        }
        if(pp_idstart((unsigned char)c)){
            long j = i + 1;
            while(j < n && pp_idpart((unsigned char)src[j]))
                j++;
            long wl = j - i;
            int is_static = 0;
            int can_acc = 0;
            long rollback = -1;
            if(pp_word(src + i, wl, "accessor")){
                if(have_prev_word && strcmp(prev_word, "static") == 0 &&
                   (prev_pre_sig == '{' || prev_pre_sig == ';' ||
                    prev_pre_sig == '}')){
                    is_static = 1;
                    can_acc = 1;
                    rollback = prev_word_out;
                }else if(!have_prev_word &&
                         (prev_sig == '{' || prev_sig == ';' ||
                          prev_sig == '}')){
                    can_acc = 1;
                }
            }
            if(can_acc){
                long p = j;
                while(p < n && (src[p] == ' ' || src[p] == '\t'))
                    p++;
                int okp = 0;
                if(p < n){
                    char d = src[p];
                    if(d != '\n' && d != '\r' && d != ';' && d != '}' &&
                       d != '=' && d != '(' && d != '#')
                        okp = 1;
                }
                long ns = p, ne = p;
                if(okp){
                    if(src[p] == '['){
                        int dep = 1;
                        p++;
                        while(p < n && dep > 0){
                            if(src[p] == '\'' || src[p] == '"'){
                                char q = src[p++];
                                while(p < n){
                                    if(src[p] == '\\' && p + 1 < n){
                                        p += 2;
                                        continue;
                                    }
                                    if(src[p] == q){
                                        p++;
                                        break;
                                    }
                                    p++;
                                }
                                continue;
                            }
                            if(src[p] == '[')
                                dep++;
                            else if(src[p] == ']')
                                dep--;
                            p++;
                        }
                        if(dep != 0)
                            okp = 0;
                        ne = p;
                    }else if(src[p] == '\'' || src[p] == '"'){
                        char q = src[p++];
                        while(p < n){
                            if(src[p] == '\\' && p + 1 < n){
                                p += 2;
                                continue;
                            }
                            if(src[p] == q){
                                p++;
                                break;
                            }
                            p++;
                        }
                        ne = p;
                    }else{
                        long ue = pp_uescape(src, n, p);
                        if(pp_idstart((unsigned char)src[p]) || ue >= 0){
                            if(ue >= 0)
                                p = ue;
                            else
                                p++;
                            for(;;){
                                if(p < n &&
                                   pp_idpart((unsigned char)src[p])){
                                    p++;
                                    continue;
                                }
                                long ue2 = pp_uescape(src, n, p);
                                if(ue2 < 0)
                                    break;
                                p = ue2;
                            }
                            ne = p;
                        }else if(src[p] >= '0' && src[p] <= '9'){
                        p++;
                        while(p < n && (pp_idpart((unsigned char)src[p]) ||
                              src[p] == '.'))
                            p++;
                        ne = p;
                    }else
                        okp = 0;
                    }
                }
                if(okp){
                    while(p < n && (src[p] == ' ' || src[p] == '\t'))
                        p++;
                    int hasinit = 0;
                    long is = p, ie = p, consume = p;
                    if(p < n && src[p] == '='){
                        hasinit = 1;
                        p++;
                        is = p;
                        int par = 0, br = 0, cur = 0;
                        while(p < n){
                            char d = src[p];
                            if(d == '\'' || d == '"'){
                                char q = src[p++];
                                while(p < n){
                                    if(src[p] == '\\' && p + 1 < n){
                                        p += 2;
                                        continue;
                                    }
                                    if(src[p] == q){
                                        p++;
                                        break;
                                    }
                                    p++;
                                }
                                continue;
                            }
                            if(d == '/' && p + 1 < n && src[p + 1] == '/'){
                                p += 2;
                                while(p < n && src[p] != '\n' &&
                                      src[p] != '\r')
                                    p++;
                                continue;
                            }
                            if(d == '/' && p + 1 < n && src[p + 1] == '*'){
                                p += 2;
                                while(p + 1 < n &&
                                      !(src[p] == '*' && src[p + 1] == '/'))
                                    p++;
                                if(p + 1 < n)
                                    p += 2;
                                continue;
                            }
                            if(par == 0 && br == 0 && cur == 0 &&
                               (d == ';' || d == '\n' || d == '\r' ||
                                d == '}'))
                                break;
                            if(d == '(')
                                par++;
                            else if(d == ')' && par > 0)
                                par--;
                            else if(d == '[')
                                br++;
                            else if(d == ']' && br > 0)
                                br--;
                            else if(d == '{')
                                cur++;
                            else if(d == '}' && cur > 0)
                                cur--;
                            p++;
                        }
                        ie = p;
                        while(ie > is && (src[ie - 1] == ' ' ||
                              src[ie - 1] == '\t'))
                            ie--;
                        while(is < ie && (src[is] == ' ' ||
                              src[is] == '\t'))
                            is++;
                        consume = p;
                        if(p < n && src[p] == ';')
                            consume = p + 1;
                    }else{
                        consume = p;
                        if(p < n && src[p] == ';')
                            consume = p + 1;
                    }
                    if(rollback >= 0)
                        olen = (size_t)rollback;
                    char priv[64];
                    snprintf(priv, sizeof(priv), "#__autoacc_%d", acc++);
                    char tmp[128];
                    if(is_static)
                        pp_app(&out, &olen, &cap, "static ", 7);
                    pp_app(&out, &olen, &cap, priv, strlen(priv));
                    if(hasinit){
                        pp_app(&out, &olen, &cap, " = ", 3);
                        pp_app(&out, &olen, &cap, src + is, ie - is);
                    }
                    pp_app(&out, &olen, &cap, "; ", 2);
                    if(is_static)
                        pp_app(&out, &olen, &cap, "static ", 7);
                    pp_app(&out, &olen, &cap, "get ", 4);
                    pp_app(&out, &olen, &cap, src + ns, ne - ns);
                    snprintf(tmp, sizeof(tmp),
                        "() { return this.%s; } ", priv);
                    pp_app(&out, &olen, &cap, tmp, strlen(tmp));
                    if(is_static)
                        pp_app(&out, &olen, &cap, "static ", 7);
                    pp_app(&out, &olen, &cap, "set ", 4);
                    pp_app(&out, &olen, &cap, src + ns, ne - ns);
                    snprintf(tmp, sizeof(tmp),
                        "(__av) { this.%s = __av; } ", priv);
                    pp_app(&out, &olen, &cap, tmp, strlen(tmp));
                    i = consume;
                    prev_sig = '}';
                    prev_word[0] = 0;
                    have_prev_word = 0;
                    regex_ok = 0;
                    continue;
                }
            }
            long outstart = olen;
            pp_app(&out, &olen, &cap, src + i, wl);
            if(wl < sizeof(prev_word)){
                memcpy(prev_word, src + i, wl);
                prev_word[wl] = 0;
                prev_pre_sig = prev_sig;
                prev_word_out = outstart;
                have_prev_word = 1;
            }else
                have_prev_word = 0;
            regex_ok = pp_regex_keyword(src + i, wl);
            prev_sig = 'i';
            i = j;
            continue;
        }
        pp_app(&out, &olen, &cap, src + i, 1);
        have_prev_word = 0;
        prev_sig = c;
        if(c == '(' || c == '[' || c == '{' || c == ',' || c == ';' ||
           c == ':' || c == '=' || c == '!' || c == '?' || c == '&' ||
           c == '|' || c == '+' || c == '-' || c == '*' || c == '%' ||
           c == '^' || c == '~' || c == '<' || c == '>')
            regex_ok = 1;
        else
            regex_ok = 0;
        i++;
    }
    *outlen = (long)olen;
    if(!out){
        out = malloc(1);
        if(!out)
            exit(1);
        out[0] = 0;
    }
    return out;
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

    if(strstr(src, "accessor")){
        long pn = 0;
        char *ps = preprocess_accessors(src, n, &pn);
        free(src);
        src = ps;
        n = pn;
    }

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
