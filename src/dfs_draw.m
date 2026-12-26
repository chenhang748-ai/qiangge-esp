// 强哥 · 三角洲行动 骨骼透视 —— 绘制层（骨骼线 / 名字 / 距离 / 雷达）

#import "dfs_draw.h"
#import "dfs_config.h"
#include <math.h>

static const int kDFSEdges[15][2] = {
    {0, 1}, {1, 2}, {2, 3},              // 头-颈-脊柱-骨盆
    {1, 4}, {4, 5}, {5, 6},              // 左臂
    {1, 7}, {7, 8}, {8, 9},              // 右臂
    {3, 10}, {10, 11}, {11, 12},         // 左腿
    {3, 13}, {13, 14}, {14, 15},         // 右腿
};

@implementation DFSESPView {
    DFSEntity _entities[DFS_MAX_PLAYERS];
    int _count;
    DFSCamera _camera;
    BOOL _hasCamera;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        _showSkeleton = DFS_ENABLE_SKELETON ? YES : NO;
        _showNames = DFS_ENABLE_NAMES ? YES : NO;
        _showDistance = DFS_ENABLE_DISTANCE ? YES : NO;
        _showRadar = DFS_ENABLE_RADAR ? YES : NO;
    }
    return self;
}

- (void)refreshWithEntities:(const DFSEntity *)entities
                      count:(int)count
                     camera:(DFSCamera)camera
                  hasCamera:(BOOL)hasCamera
{
    if (count < 0) count = 0;
    if (count > DFS_MAX_PLAYERS) count = DFS_MAX_PLAYERS;
    if (entities && count) memcpy(_entities, entities, sizeof(DFSEntity) * (size_t)count);
    _count = entities ? count : 0;
    _camera = camera;
    _hasCamera = hasCamera;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect
{
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;

    UIColor *enemy = [UIColor colorWithRed:DFS_COLOR_ENEMY_R green:DFS_COLOR_ENEMY_G
                                      blue:DFS_COLOR_ENEMY_B alpha:1.0];
    UIColor *textColor = [UIColor colorWithRed:DFS_COLOR_TEXT_R green:DFS_COLOR_TEXT_G
                                          blue:DFS_COLOR_TEXT_B alpha:1.0];
    NSDictionary *attrs = @{
        NSFontAttributeName: [UIFont monospacedSystemFontOfSize:DFS_FONT_SIZE
                                                          weight:UIFontWeightSemibold],
        NSForegroundColorAttributeName: textColor,
    };

    if (_showSkeleton) {
        for (int i = 0; i < _count; i++) {
            const DFSEntity *e = &_entities[i];
            if (!e->valid || !e->onScreen) continue;

            CGContextSetStrokeColorWithColor(ctx, enemy.CGColor);
            CGContextSetLineWidth(ctx, DFS_LINE_WIDTH);
            CGContextSetLineCap(ctx, kCGLineCapRound);
            for (int k = 0; k < 15; k++) {
                int a = kDFSEdges[k][0], b = kDFSEdges[k][1];
                if (!e->boneValid[a] || !e->boneValid[b]) continue;
                CGContextMoveToPoint(ctx, e->boneX[a], e->boneY[a]);
                CGContextAddLineToPoint(ctx, e->boneX[b], e->boneY[b]);
                CGContextStrokePath(ctx);
            }

            // 头：小圆圈
            if (e->boneValid[0]) {
                CGFloat r = DFS_HEAD_RADIUS;
                CGContextSetLineWidth(ctx, DFS_LINE_WIDTH_HEAD);
                CGContextStrokeEllipseInRect(ctx, CGRectMake(
                    e->boneX[0] - r, e->boneY[0] - r, r * 2, r * 2));
            }
        }
    }

    if (_showNames || _showDistance) {
        for (int i = 0; i < _count; i++) {
            const DFSEntity *e = &_entities[i];
            if (!e->valid || !e->onScreen) continue;
            NSString *line = @"";
            if (_showNames && e->name[0]) {
                line = [NSString stringWithUTF8String:e->name] ?: @"";
            }
            if (_showDistance) {
                NSString *d = [NSString stringWithFormat:@"%dm", (int)lroundf(e->distance)];
                line = line.length ? [NSString stringWithFormat:@"%@ %@", line, d] : d;
            }
            if (!line.length) continue;
            [line drawAtPoint:CGPointMake(e->boxTopX - 14, e->boxTopY - 15)
               withAttributes:attrs];
        }
    }

    if (_showRadar && _hasCamera) [self drawRadarInContext:ctx enemy:enemy];

    // 水印
    NSString *mark = DFS_WATERMARK;
    NSDictionary *markAttrs = @{
        NSFontAttributeName: [UIFont systemFontOfSize:10 weight:UIFontWeightMedium],
        NSForegroundColorAttributeName: [textColor colorWithAlphaComponent:0.55],
    };
    [mark drawAtPoint:CGPointMake(12, 8) withAttributes:markAttrs];
}

- (void)drawRadarInContext:(CGContextRef)ctx enemy:(UIColor *)enemy
{
    CGFloat size = DFS_RADAR_SIZE;
    if (size > self.bounds.size.width * 0.45) size = self.bounds.size.width * 0.45;
    CGRect r = CGRectMake(14, self.bounds.size.height - size - 14, size, size);
    CGPoint c = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
    CGFloat radius = size * 0.5f;

    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithRed:DFS_COLOR_RADAR_R
                                                           green:DFS_COLOR_RADAR_G
                                                            blue:DFS_COLOR_RADAR_B
                                                           alpha:0.55].CGColor);
    CGContextSetLineWidth(ctx, 1.0);
    CGContextStrokeEllipseInRect(ctx, r);

    const float deg = 3.14159265358979323846f / 180.0f;
    float yaw = _camera.rotation.yaw * deg;
    float sy = sinf(yaw), cy = cosf(yaw);
    float range = DFS_RADAR_RANGE > 1.0f ? DFS_RADAR_RANGE : 120.0f;

    for (int i = 0; i < _count; i++) {
        const DFSEntity *e = &_entities[i];
        if (!e->valid) continue;
        float dx = (e->world.x - _camera.location.x) / 100.0f;
        float dy = (e->world.y - _camera.location.y) / 100.0f;
        float fwd = dx * cy + dy * sy;         // 前方
        float right = -dx * sy + dy * cy;      // 右侧
        float scale = radius / range;
        CGPoint p = CGPointMake(c.x + right * scale, c.y - fwd * scale);
        if (hypotf(p.x - c.x, p.y - c.y) > radius) continue;
        CGContextSetFillColorWithColor(ctx, enemy.CGColor);
        CGContextFillEllipseInRect(ctx, CGRectMake(p.x - 2.5, p.y - 2.5, 5, 5));
    }
}

- (UIImage *)snapshotImage
{
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc]
        initWithSize:self.bounds.size format:fmt];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [self.layer renderInContext:ctx.CGContext];
    }];
}

@end
