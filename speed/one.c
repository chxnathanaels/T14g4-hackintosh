#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
int main(int n,char**v){void*h=dlopen(v[1],RTLD_NOW);if(!h){puts(dlerror());return 1;}
int(*tr)(const char*,const char*,uint8_t**,size_t*,char*,size_t)=dlsym(h,"nvmtl_translate");void(*fr)(uint8_t*,size_t)=dlsym(h,"nvmtl_translate_free");
int reps=atoi(v[2]);double tot=0;for(int i=3;i<n;i++){FILE*f=fopen(v[i],"rb");fseek(f,0,SEEK_END);long z=ftell(f);rewind(f);char*b=calloc(1,z+1);fread(b,1,z,f);fclose(f);
const char*st=strstr(b,"\n!air.vertex = ")?"vertex":strstr(b,"\n!air.fragment = ")?"fragment":"kernel";
struct timespec a,c;clock_gettime(CLOCK_MONOTONIC,&a);for(int r=0;r<reps;r++){uint8_t*o=0;size_t l=0;char e[2048];if(!tr(b,st,&o,&l,e,sizeof e))fr(o,l);}clock_gettime(CLOCK_MONOTONIC,&c);
double t=(c.tv_sec-a.tv_sec)+(c.tv_nsec-a.tv_nsec)/1e9;tot+=t;if(getenv("V"))printf("%8.2f ms %7ld %s\n",t*1e3/reps,z,strrchr(v[i],'/')?strrchr(v[i],'/')+1:v[i]);free(b);}
printf("total %.1f ms/pass\n",tot*1e3/reps);}
