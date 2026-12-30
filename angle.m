// Runs Chrome's own ANGLE (Metal) in this process, links the shaders in glsl/ and writes the Metal source ANGLE compiles.
#import <Metal/Metal.h>
#import <objc/runtime.h>
#include <dlfcn.h>
typedef intptr_t P; typedef int I;
static NSString *cur; static int part; static NSString *outd;
static id (*o1)(id,SEL,NSString*,MTLCompileOptions*,NSError**); static void (*o2)(id,SEL,NSString*,MTLCompileOptions*,id);
static void keep(NSString *s,MTLCompileOptions *o){ @synchronized(outd){ if(!cur) return; NSString *n=[NSString stringWithFormat:@"%@/%@-%d.metal",outd,cur,part++]; [s writeToFile:n atomically:YES encoding:4 error:nil];
 printf("%s: lang %lx fast %d macros %s\n",n.lastPathComponent.UTF8String,(long)o.languageVersion,(int)o.fastMathEnabled,[[o.preprocessorMacros description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "].UTF8String);} }
static void lib(id l){ SEL q=sel_registerName("libraryDataContents"); if(!l||![l respondsToSelector:q]){puts("no contents");return;} NSData*d=((id(*)(id,SEL))[l methodForSelector:q])(l,q); [d writeToFile:[NSString stringWithFormat:@"%@/%@-%d.metallib",outd,cur,part-1] atomically:YES]; }
static id h1(id s,SEL c,NSString*a,MTLCompileOptions*o,NSError**e){keep(a,o);id l=o1(s,c,a,o,e);lib(l);return l;}
static void h2(id s,SEL c,NSString*a,MTLCompileOptions*o,id b){keep(a,o);o2(s,c,a,o,^(id l,NSError*e){lib(l);((void(^)(id,NSError*))b)(l,e);});}
int main(int c,char**v){@autoreleasepool{ setvbuf(stdout,0,_IONBF,0); outd=@(v[2]);
 id<MTLDevice> d=MTLCreateSystemDefaultDevice(); printf("device %s\n",d.name.UTF8String); if(!d) return 2;
 Class k=object_getClass(d); Method m=class_getInstanceMethod(k,@selector(newLibraryWithSource:options:error:)); if(m) o1=(void*)method_setImplementation(m,(IMP)h1);
 m=class_getInstanceMethod(k,@selector(newLibraryWithSource:options:completionHandler:)); if(m) o2=(void*)method_setImplementation(m,(IMP)h2);
 NSString *L=@(v[1]); m=class_getInstanceMethod(k,@selector(supportsFamily:)); if(m) method_setImplementation(m,imp_implementationWithBlock(^BOOL(id s,long f){BOOL r=f==2001||f==2002||f==3001||f==3002; return r;}));
 for(NSString*q in @[@"supportsFeatureSet:"]){ m=class_getInstanceMethod(k,NSSelectorFromString(q)); if(m) method_setImplementation(m,imp_implementationWithBlock(^BOOL(id s,long f){printf("featureset %ld\n",f);return f>=10000&&f<10010;})); }
 void*g=dlopen(L.UTF8String,RTLD_NOW|RTLD_GLOBAL); if(!g){puts(dlerror());return 3;}
#define G(r,n,...) r(*n)(__VA_ARGS__)=dlsym(g,#n); if(!n) n=dlsym(g,"E" #n); if(!n) printf("no " #n "\n");
 void*(*eglGetPlatformDisplay)(unsigned,void*,const P*)=dlsym(g,"EGL_GetPlatformDisplay"); I(*init)(void*,I*,I*)=dlsym(g,"EGL_Initialize"); I(*cc)(void*,const I*,void**,I,I*)=dlsym(g,"EGL_ChooseConfig");
 void*(*mk)(void*,void*,void*,const I*)=dlsym(g,"EGL_CreateContext"); I(*mc)(void*,void*,void*,void*)=dlsym(g,"EGL_MakeCurrent"); I(*er)(void)=dlsym(g,"EGL_GetError"); void*(*pa)(const char*)=dlsym(g,"EGL_GetProcAddress"); void*(*pb)(void*,void*,const I*)=dlsym(g,"EGL_CreatePbufferSurface");
 if(!eglGetPlatformDisplay||!pa){puts("no EGL entry");return 4;}
 P at[]={0x3203,0x3489,0x3038}; void*dp=eglGetPlatformDisplay(0x3202,0,at); printf("dpy %p err %x\n",dp,er()); if(!dp){P a2[]={0x3203,0x3489,0x320A,0x3489,0x3038};(void)a2; const char*(*qs)(void*,I)=dlsym(g,"EGL_QueryString"); puts(qs(0,0x3055)); dp=((void*(*)(unsigned,void*,const I*))dlsym(g,"EGL_GetPlatformDisplayEXT"))(0x3202,0,(I[]){0x3203,0x3489,0x3038}); printf("ext %p %x\n",dp,er());} I a=0,b=0; printf("init %d",init(dp,&a,&b)); printf(" err %x\n",er());
 I ca[]={0x3033,1,0x3040,0x40,0x3024,8,0x3021,8,0x3038}; void*cf=0; I n=0; cc(dp,ca,&cf,1,&n); I xa[]={0x3098,3,0x30FB,0,0x33AC,1,0x3038}; void*x=mk(dp,cf,0,xa); I sa[]={0x3057,64,0x3056,64,0x3038}; void*sf=pb(dp,cf,sa); printf("ctx %p make %d err %x\n",x,mc(dp,sf,sf,x),er());
 unsigned(*cs)(unsigned)=pa("glCreateShader"),(*cp)(void)=pa("glCreateProgram"); void(*ss)(unsigned,I,const char**,const I*)=pa("glShaderSource"),(*co)(unsigned)=pa("glCompileShader"),(*as)(unsigned,unsigned)=pa("glAttachShader"),(*lp)(unsigned)=pa("glLinkProgram"),(*gi)(unsigned,unsigned,I*)=pa("glGetProgramiv"),(*gs)(unsigned,I,I*,char*)=pa("glGetShaderInfoLog"),(*gl)(unsigned,I,I*,char*)=pa("glGetProgramInfoLog");
 for(NSString*f in [[[NSFileManager defaultManager] contentsOfDirectoryAtPath:@"glsl" error:nil] sortedArrayUsingSelector:@selector(compare:)]){ NSString*s=[NSString stringWithContentsOfFile:[@"glsl/" stringByAppendingString:f] encoding:4 error:nil]; BOOL es3=[s hasPrefix:@"#version 300 es"];
  const char*vs=es3?"#version 300 es\nin vec2 p;out vec2 v;void main(){v=p*.5+.5;gl_Position=vec4(p,0,1);}":"attribute vec2 p;varying vec2 v;void main(){v=p*.5+.5;gl_Position=vec4(p,0,1);}",*fs=s.UTF8String;
  if(![f hasSuffix:@".frag"])continue; NSString*vv=[NSString stringWithContentsOfFile:[NSString stringWithFormat:@"glsl/%@.vert",f.stringByDeletingPathExtension] encoding:4 error:nil]; if(vv)vs=vv.UTF8String;
  unsigned V=cs(0x8B31),F=cs(0x8B30),pr=cp(); ss(V,1,&vs,0);ss(F,1,&fs,0);co(V);co(F);char lg[2000]={0};gs(F,2000,0,lg);if(*lg)printf("%s: %s\n",f.UTF8String,lg); as(pr,V);as(pr,F); @synchronized(outd){cur=f.stringByDeletingPathExtension;part=0;} lp(pr);I ok=0;gi(pr,0x8B82,&ok);if(!ok){gl(pr,2000,0,lg);printf("%s LINK %s\n",f.UTF8String,lg);} }
 usleep(500000);} return 0;}
