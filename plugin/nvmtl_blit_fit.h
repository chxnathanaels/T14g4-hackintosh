/* nvmtl_blit_fit.h - a blit whose region is larger than the texture level it names.
   Metal calls such a copy invalid, but Apple's drivers copy the part that fits, and apps rely on it: Affinity keeps one
   512x512 staging buffer for every canvas tile and names all of it for a 308x308 tile. Refusing the copy left the tile empty.
   Only a region that begins inside the texture is cut; one that begins outside it is left for the checks that refuse it. */
#ifndef NVMTL_BLIT_FIT_H
#define NVMTL_BLIT_FIT_H
#include <stdint.h>
/* `size` texels from `origin`, along an edge of `extent` texels at level 0: what fits at `level` */
static inline uint64_t nvmtl_blit_fit(uint64_t origin, uint64_t size, uint32_t extent, uint64_t level)
{
    uint64_t edge = level < 32 ? extent >> level : 0; if (!edge) edge = 1;
    return origin < edge && size > edge - origin ? edge - origin : size;
}
#endif
