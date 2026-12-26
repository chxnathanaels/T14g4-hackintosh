// airtext <libLLVM.dylib> <out folder> <file.air>...: writes <name>.ll (as XeGfx reads a shader) and <name>.p5.ll (with
// NVMTL_CANONICAL_POINTERS=1). The steps and their order are those of plugin/NVMTLLibraryLoad.m in XeGfx 0.3.0.
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define F(r, n, ...) static r (*n)(__VA_ARGS__)
F(void *, LLVMContextCreate, void);
F(void, LLVMContextDispose, void *);
F(void *, LLVMCreateMemoryBufferWithMemoryRangeCopy, const char *, size_t, const char *);
F(void, LLVMDisposeMemoryBuffer, void *);
F(int, LLVMParseBitcodeInContext2, void *, void *, void **);
F(char *, LLVMPrintModuleToString, void *);
F(void, LLVMDisposeModule, void *);
F(void, LLVMDisposeMessage, char *);
F(void *, LLVMRunPasses, void *, const char *, void *, void *);
F(void *, LLVMCreatePassBuilderOptions, void);
F(void, LLVMDisposePassBuilderOptions, void *);
F(char *, LLVMGetErrorMessage, void *);
F(void *, LLVMGetFirstUse, void *);
F(void *, LLVMGetNextUse, void *);
F(void *, LLVMGetUser, void *);
F(void *, LLVMGetModuleContext, void *);
F(void *, LLVMGetFirstFunction, void *);
F(void *, LLVMGetNextFunction, void *);
F(int, LLVMGetLinkage, void *);
F(void *, LLVMIsACallInst, void *);
F(void *, LLVMGetCalledValue, void *);
F(unsigned, LLVMGetEnumAttributeKindForName, const char *, size_t);
F(void *, LLVMCreateEnumAttribute, void *, unsigned, uint64_t);
F(void, LLVMAddAttributeAtIndex, void *, unsigned, void *);
F(void *, LLVMGetEnumAttributeAtIndex, void *, unsigned, unsigned);
F(void *, LLVMGetInstructionParent, void *);
F(void *, LLVMGetBasicBlockParent, void *);
F(void *, LLVMGetFirstBasicBlock, void *);
F(void *, LLVMGetNextBasicBlock, void *);
F(void *, LLVMGetFirstInstruction, void *);
F(void *, LLVMGetNextInstruction, void *);
F(void *, LLVMIsAPHINode, void *);
F(void *, LLVMIsASelectInst, void *);
F(void *, LLVMTypeOf, void *);
F(int, LLVMGetTypeKind, void *);
F(void, LLVMContextSetDiagnosticHandler, void *, void (*)(void *, void *), void *);
static void quiet(void *d, void *c) { (void)d; (void)c; }
static void run(void *m, const char *p) {
    void *o = LLVMCreatePassBuilderOptions(), *e = LLVMRunPasses(m, p, NULL, o);
    LLVMDisposePassBuilderOptions(o);
    if (e) printf("PASS %s: %s\n", p, LLVMGetErrorMessage(e));
}
static void inl(void *m) {
    unsigned a = LLVMGetEnumAttributeKindForName("alwaysinline", 12), no = LLVMGetEnumAttributeKindForName("noinline", 8);
    for (void *f = LLVMGetFirstFunction(m); f; f = LLVMGetNextFunction(f)) {
        int l = LLVMGetLinkage(f);
        if (l != 8 && l != 9) continue;
        void *u = LLVMGetFirstUse(f);
        if (!u || LLVMGetNextUse(u)) continue;
        void *c = LLVMGetUser(u);
        if (!LLVMIsACallInst(c) || LLVMGetCalledValue(c) != f) continue;
        if (LLVMGetBasicBlockParent(LLVMGetInstructionParent(c)) == f || LLVMGetEnumAttributeAtIndex(f, ~0u, no)) continue;
        LLVMAddAttributeAtIndex(f, ~0u, LLVMCreateEnumAttribute(LLVMGetModuleContext(m), a, 0));
    }
}
static int choice(void *m) {
    for (void *f = LLVMGetFirstFunction(m); f; f = LLVMGetNextFunction(f))
        for (void *b = LLVMGetFirstBasicBlock(f); b; b = LLVMGetNextBasicBlock(b))
            for (void *i = LLVMGetFirstInstruction(b); i; i = LLVMGetNextInstruction(i))
                if ((LLVMIsAPHINode(i) || LLVMIsASelectInst(i)) && LLVMGetTypeKind(LLVMTypeOf(i)) == 12) return 1;
    return 0;
}
int main(int n, char **v) {
    void *h = n > 3 ? dlopen(v[1], RTLD_NOW) : NULL;
    if (!h) { puts(n > 3 ? dlerror() : "usage"); return 1; }
#define L(f) if (!(f = dlsym(h, #f))) { puts("missing " #f); return 1; }
    L(LLVMContextCreate) L(LLVMContextDispose) L(LLVMCreateMemoryBufferWithMemoryRangeCopy) L(LLVMDisposeMemoryBuffer)
    L(LLVMParseBitcodeInContext2) L(LLVMPrintModuleToString) L(LLVMDisposeModule) L(LLVMDisposeMessage) L(LLVMRunPasses)
    L(LLVMCreatePassBuilderOptions) L(LLVMDisposePassBuilderOptions) L(LLVMGetErrorMessage) L(LLVMGetFirstUse) L(LLVMGetNextUse)
    L(LLVMGetUser) L(LLVMGetModuleContext) L(LLVMGetFirstFunction) L(LLVMGetNextFunction) L(LLVMGetLinkage) L(LLVMIsACallInst)
    L(LLVMGetCalledValue) L(LLVMGetEnumAttributeKindForName) L(LLVMCreateEnumAttribute) L(LLVMAddAttributeAtIndex)
    L(LLVMGetEnumAttributeAtIndex) L(LLVMGetInstructionParent) L(LLVMGetBasicBlockParent) L(LLVMGetFirstBasicBlock)
    L(LLVMGetNextBasicBlock) L(LLVMGetFirstInstruction) L(LLVMGetNextInstruction) L(LLVMIsAPHINode) L(LLVMIsASelectInst)
    L(LLVMTypeOf) L(LLVMGetTypeKind) L(LLVMContextSetDiagnosticHandler)
    int bad = 0;
    for (int k = 3; k < n; k++)
        for (int mode = 0; mode < 2; mode++) {
            FILE *f = fopen(v[k], "rb");
            if (!f) { bad++; continue; }
            fseek(f, 0, SEEK_END);
            long z = ftell(f);
            rewind(f);
            char *b = malloc(z);
            fread(b, 1, z, f);
            fclose(f);
            void *c = LLVMContextCreate();
            LLVMContextSetDiagnosticHandler(c, quiet, NULL);
            void *mb = LLVMCreateMemoryBufferWithMemoryRangeCopy(b, z, "nvmtl-air"), *m = NULL;
            const char *base = strrchr(v[k], '/') ? strrchr(v[k], '/') + 1 : v[k];
            char out[2048];
            snprintf(out, sizeof out, "%s/%.*s%s", v[2], (int)strcspn(base, "."), base, mode ? ".p5.ll" : ".ll");
            if (!LLVMParseBitcodeInContext2(c, mb, &m) && m) {
                if (mode) {
                    inl(m);
                    run(m, "always-inline,function(sroa,simplifycfg)");
                    if (choice(m)) run(m, "function(instcombine,simplifycfg)");
                }
                char *t = LLVMPrintModuleToString(m);
                FILE *o = fopen(out, "wb");
                if (o) { fwrite(t, 1, strlen(t), o); fclose(o); }
                LLVMDisposeMessage(t);
                LLVMDisposeModule(m);
            } else {
                printf("UNREADABLE %s\n", v[k]);
                bad++;
            }
            LLVMDisposeMemoryBuffer(mb);
            LLVMContextDispose(c);
            free(b);
        }
    printf("airtext: %d files, %d unreadable\n", n - 3, bad);
    return 0;
}
