// 人身上的面自己报深度。平时是空的；高通的显卡（world3d/tiles3d.gd 认）上打开。
// 那种显卡先拿一张 8 × 8 一格的粗深度图筛一遍，整格整格地丢。12-31 在 S25 Ultra 上它把看得见的衣服、脸、头发也丢了，
// 露出后头描边那层黑壳，人就成了马赛克。面自己报了深度，这一笔就不走那道筛子。报的数和原来一样，画面不变。
#ifdef TILE_GPU
#define OWN_DEPTH DEPTH = FRAGCOORD.z;
#else
#define OWN_DEPTH
#endif
