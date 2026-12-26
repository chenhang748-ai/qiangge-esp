// 强哥 · 三角洲行动 骨骼透视 —— 绘制层（骨骼线 / 名字 / 距离 / 雷达）

#ifndef DFS_DRAW_H
#define DFS_DRAW_H

#import <UIKit/UIKit.h>
#import "dfs_esp.h"

@interface DFSESPView : UIView
@property(nonatomic, assign) BOOL showSkeleton;
@property(nonatomic, assign) BOOL showNames;
@property(nonatomic, assign) BOOL showDistance;
@property(nonatomic, assign) BOOL showRadar;

- (void)refreshWithEntities:(const DFSEntity *)entities
                      count:(int)count
                     camera:(DFSCamera)camera
                  hasCamera:(BOOL)hasCamera;

// 当前帧渲染成 UIImage（后续推 SpringBoard overlay 用这个）
- (UIImage *)snapshotImage;
@end

#endif
