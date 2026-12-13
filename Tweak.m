// HoKCheat 免越狱 dylib
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <string.h>
#import <math.h>

#pragma mark - il2cpp 声明

typedef struct Il2CppDomain Il2CppDomain;
typedef struct Il2CppAssembly Il2CppAssembly;
typedef struct Il2CppImage Il2CppImage;
typedef struct Il2CppClass Il2CppClass;
typedef struct MethodInfo MethodInfo;
typedef struct FieldInfo FieldInfo;
typedef struct Il2CppType Il2CppType;
typedef struct Il2CppObject Il2CppObject;
typedef struct Il2CppArrayBounds Il2CppArrayBounds;

struct Il2CppObject { Il2CppClass *klass; void *monitor; };
struct Il2CppArray { Il2CppObject obj; Il2CppArrayBounds *bounds; uintptr_t max_length; };
typedef struct { float x, y, z; } V3;

static Il2CppDomain *(*p_domain_get)(void);
static const Il2CppAssembly **(*p_domain_get_assemblies)(const Il2CppDomain *, size_t *);
static Il2CppImage *(*p_assembly_get_image)(const Il2CppAssembly *);
static const char *(*p_class_get_name)(Il2CppClass *);
static const char *(*p_class_get_namespace)(Il2CppClass *);
static Il2CppClass *(*p_class_from_name)(const Il2CppImage *, const char *, const char *);
static Il2CppClass *(*p_class_get_parent)(Il2CppClass *);
static MethodInfo *(*p_class_get_method_from_name)(Il2CppClass *, const char *, int);
static const MethodInfo *(*p_class_get_methods)(Il2CppClass *, void **);
static const char *(*p_method_get_name)(const MethodInfo *);
static uint32_t (*p_method_get_param_count)(const MethodInfo *);
static uint32_t (*p_method_get_flags)(const MethodInfo *, uint32_t *);
static const Il2CppType *(*p_method_get_param)(const MethodInfo *, uint32_t);
static FieldInfo *(*p_class_get_fields)(Il2CppClass *, void **);
static const char *(*p_field_get_name)(FieldInfo *);
static const Il2CppType *(*p_field_get_type)(FieldInfo *);
static char *(*p_type_get_name)(const Il2CppType *);
static const Il2CppType *(*p_class_get_type)(Il2CppClass *);
static Il2CppObject *(*p_type_get_object)(const Il2CppType *);
static Il2CppObject *(*p_runtime_invoke)(const MethodInfo *, void *, void **, Il2CppObject **);
static Il2CppObject *(*p_value_box)(Il2CppClass *, void *);
static void *(*p_object_unbox)(Il2CppObject *);
static void (*p_field_get_value)(Il2CppObject *, FieldInfo *, void *);
static void (*p_field_set_value)(Il2CppObject *, FieldInfo *, void *);
static size_t (*p_image_get_class_count)(const Il2CppImage *);
static const Il2CppClass *(*p_image_get_class)(const Il2CppImage *, size_t);

static void *sym(const char *name) {
    void *p = dlsym(RTLD_DEFAULT, name);
    if (p) return p;
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        const char *path = _dyld_get_image_name(i);
        if (!path) continue;
        void *h = dlopen(path, RTLD_LAZY | RTLD_NOLOAD);
        if (!h) continue;
        p = dlsym(h, name);
        if (p) return p;
    }
    return NULL;
}

static BOOL loadIL2CPP(void) {
#define S(v, n) p_##v = (__typeof__(p_##v))sym("il2cpp_" #n)
    S(domain_get, domain_get);
    S(domain_get_assemblies, domain_get_assemblies);
    S(assembly_get_image, assembly_get_image);
    S(class_get_name, class_get_name);
    S(class_get_namespace, class_get_namespace);
    S(class_from_name, class_from_name);
    S(class_get_parent, class_get_parent);
    S(class_get_method_from_name, class_get_method_from_name);
    S(class_get_methods, class_get_methods);
    S(method_get_name, method_get_name);
    S(method_get_param_count, method_get_param_count);
    S(method_get_flags, method_get_flags);
    S(method_get_param, method_get_param);
    S(class_get_fields, class_get_fields);
    S(field_get_name, field_get_name);
    S(field_get_type, field_get_type);
    S(type_get_name, type_get_name);
    S(class_get_type, class_get_type);
    S(type_get_object, type_get_object);
    S(runtime_invoke, runtime_invoke);
    S(value_box, value_box);
    S(object_unbox, object_unbox);
    S(field_get_value, field_get_value);
    S(field_set_value, field_set_value);
    S(image_get_class_count, image_get_class_count);
    S(image_get_class, image_get_class);
#undef S
    return p_domain_get && p_domain_get_assemblies && p_runtime_invoke &&
           p_object_unbox && p_class_get_fields && p_class_get_methods;
}

#pragma mark - 通用工具

static Il2CppClass *findClassByName(const char *name) {
    static const char *nss[] = { "", "UnityEngine", "System" };
    size_t n = 0;
    const Il2CppAssembly **asms = p_domain_get_assemblies(p_domain_get(), &n);
    if (!asms) return NULL;
    for (size_t i = 0; i < n; i++) {
        Il2CppImage *img = p_assembly_get_image(asms[i]);
        if (!img) continue;
        for (size_t k = 0; k < sizeof(nss) / sizeof(nss[0]); k++) {
            Il2CppClass *c = p_class_from_name(img, nss[k], name);
            if (c) return c;
        }
    }
    return NULL;
}

static BOOL typeIsFloat(const Il2CppType *t) {
    if (!t || !p_type_get_name) return NO;
    const char *n = p_type_get_name(t);
    return n && strstr(n, "Single") != NULL;
}

static BOOL typeIsInt(const Il2CppType *t) {
    if (!t || !p_type_get_name) return NO;
    const char *n = p_type_get_name(t);
    return n && (strstr(n, "Int32") || strstr(n, "Int64") || strstr(n, "Byte") || strstr(n, "UInt32"));
}

static float fget(Il2CppObject *o, FieldInfo *f) {
    float v = 0;
    if (!o || !f) return 0;
    @try { p_field_get_value(o, f, &v); } @catch (...) {}
    return v;
}

static void fset(Il2CppObject *o, FieldInfo *f, float v) {
    if (!o || !f) return;
    @try { p_field_set_value(o, f, &v); } @catch (...) {}
}

#pragma mark - 候选类扫描

@interface Cand : NSObject
@property (nonatomic, assign) Il2CppClass *klass;
@property (nonatomic, copy) NSString *fullName;
@property (nonatomic, assign) int score;
@property (nonatomic, assign) int instCount;
@property (nonatomic, assign) FieldInfo *hp;
@property (nonatomic, assign) FieldInfo *maxHp;
@property (nonatomic, assign) FieldInfo *camp;
@property (nonatomic, copy) NSString *fieldNames;
@end

@implementation Cand
@end

static NSMutableArray<Cand *> *g_cands;
static Cand *g_winner;
static BOOL g_ready = NO;
static MethodInfo *mi_findObjs = NULL;
static int g_findArgc = 1;
static Il2CppClass *cls_obj = NULL, *cls_v3 = NULL, *cls_i32 = NULL, *cls_cam = NULL;
static MethodInfo *mi_getTransform = NULL, *mi_getPosition = NULL;
static MethodInfo *mi_getMain = NULL, *mi_w2s = NULL;
static MethodInfo *mi_screenW = NULL, *mi_screenH = NULL;
static MethodInfo *mi_local = NULL, *mi_attack = NULL;
static BOOL g_esp = YES, g_lockHp = NO, g_aim = NO;
static NSTimeInterval g_lastAtk = 0;
static void panelRefreshNow(void);
static BOOL resolveUnity(void) {
    cls_obj = findClassByName("Object");
    cls_v3  = findClassByName("Vector3");
    cls_i32 = findClassByName("Int32");
    cls_cam = findClassByName("Camera");
    if (!cls_obj || !cls_v3 || !cls_cam) return NO;

    Il2CppClass *tr = findClassByName("Transform");
    Il2CppClass *sc = findClassByName("Screen");

    mi_findObjs = p_class_get_method_from_name(cls_obj, "FindObjectsOfType", 1);
    g_findArgc = 1;
    if (!mi_findObjs) {
        mi_findObjs = p_class_get_method_from_name(cls_obj, "FindObjectsByType", 2);
        g_findArgc = 2;
    }
    if (tr) {
        mi_getTransform = p_class_get_method_from_name(tr, "get_transform", 0);
        mi_getPosition  = p_class_get_method_from_name(tr, "get_position", 0);
    }
    mi_getMain = p_class_get_method_from_name(cls_cam, "get_main", 0);
    mi_w2s     = p_class_get_method_from_name(cls_cam, "WorldToScreenPoint", 1);
    if (sc) {
        mi_screenW = p_class_get_method_from_name(sc, "get_width", 0);
        mi_screenH = p_class_get_method_from_name(sc, "get_height", 0);
    }
    return mi_findObjs && mi_getTransform && mi_getPosition && mi_getMain && mi_w2s;
}

static NSArray *instancesOf(Il2CppClass *c) {
    NSMutableArray *out = [NSMutableArray array];
    if (!c || !mi_findObjs) return out;
    Il2CppObject *t = p_type_get_object(p_class_get_type(c));
    if (!t) return out;
    void *args[2] = { t, NULL };
    if (g_findArgc == 2 && cls_i32) {
        int sm = 0;
        args[1] = p_value_box(cls_i32, &sm);
    }
    Il2CppArray *arr = (Il2CppArray *)p_runtime_invoke(mi_findObjs, NULL, args, NULL);
    if (!arr) return out;
    uint8_t *base = (uint8_t *)arr + sizeof(Il2CppArray);
    for (uintptr_t i = 0; i < arr->max_length; i++) {
        void *o = *(void **)(base + i * sizeof(void *));
        if (o) [out addObject:[NSValue valueWithPointer:o]];
    }
    return out;
}

static void scanMetadata(void) {
    NSMutableArray *list = [NSMutableArray array];
    @try {
        size_t asmCount = 0;
        const Il2CppAssembly **asms = p_domain_get_assemblies(p_domain_get(), &asmCount);
        for (size_t i = 0; i < asmCount; i++) {
            Il2CppImage *img = p_assembly_get_image(asms[i]);
            if (!img) continue;
            size_t n = p_image_get_class_count ? p_image_get_class_count(img) : 0;
            if (!p_image_get_class || !p_image_get_class_count) continue;
            for (size_t k = 0; k < n; k++) {
                Il2CppClass *c = (Il2CppClass *)p_image_get_class(img, k);
                if (!c) continue;
                const char *nm = p_class_get_name(c);
                const char *ns = p_class_get_namespace ? p_class_get_namespace(c) : "";
                if (!nm) continue;
                NSString *name = @(nm);
                NSString *nspace = ns ? @(ns) : @"";
                if ([nspace hasPrefix:@"System"] || [nspace hasPrefix:@"Microsoft"]) continue;

                BOOL hasTransform = p_class_get_method_from_name(c, "get_transform", 0) != NULL;
                FieldInfo *hp = NULL, *maxHp = NULL, *camp = NULL;
                int floatCnt = 0;
                NSMutableArray *fn = [NSMutableArray array];
                void *it = NULL;
                FieldInfo *f = NULL;
                while ((f = p_class_get_fields(c, &it))) {
                    const char *fname = p_field_get_name(f);
                    if (!fname) continue;
                    NSString *low = [@(fname) lowercaseString];
                    const Il2CppType *ft = p_field_get_type(f);
                    if (typeIsFloat(ft)) {
                        floatCnt++;
                        if (fn.count < 5) [fn addObject:@(fname)];
                        BOOL hpish = [low containsString:@"hp"] || [low containsString:@"health"] ||
                                     [low containsString:@"blood"] || [low containsString:@"life"];
                        if (hpish) {
                            if ([low containsString:@"max"] || [low containsString:@"total"]) {
                                if (!maxHp) maxHp = f;
                            } else if (!hp) hp = f;
                        }
                    } else if (typeIsInt(ft) && !camp) {
                        if ([low containsString:@"camp"] || [low containsString:@"team"] || [low containsString:@"side"])
                            camp = f;
                    }
                }
                if (!hasTransform && !hp) continue;

                int score = 0;
                if (hasTransform) score += 4;
                if (hp) score += 6;
                if (maxHp) score += 3;
                if (camp) score += 2;
                NSString *lowName = name.lowercaseString;
                NSArray *kw = @[@"hero", @"player", @"unit", @"actor", @"avatar", @"role", @"entity", @"fight", @"soldier"];
                for (NSString *k in kw) if ([lowName containsString:k]) { score += 4; break; }
                if (floatCnt >= 8) score += 1;
                if (score < 8) continue;

                Cand *cd = [Cand new];
                cd.klass = c;
                cd.fullName = nspace.length ? [NSString stringWithFormat:@"%@.%@", nspace, name] : name;
                cd.score = score;
                cd.hp = hp;
                cd.maxHp = maxHp;
                cd.camp = camp;
                cd.fieldNames = [fn componentsJoinedByString:@","];
                [list addObject:cd];
            }
        }
    } @catch (...) {}

    [list sortUsingComparator:^NSComparisonResult(Cand *a, Cand *b) {
        return a.score > b.score ? NSOrderedAscending : NSOrderedDescending;
    }];
    if (list.count > 30) [list removeObjectsInRange:NSMakeRange(30, list.count - 30)];

    dispatch_async(dispatch_get_main_queue(), ^{
        g_cands = list;
        for (Cand *cd in list) cd.instCount = (int)instancesOf(cd.klass).count;
        Cand *best = nil;
        for (Cand *cd in list) {
            if (cd.instCount >= 2 && cd.instCount <= 120) { best = cd; break; }
        }
        if (!best) for (Cand *cd in list) if (cd.instCount >= 2) { best = cd; break; }
        g_winner = best;
        if (best) {
            mi_local = NULL;
            void *it = NULL;
            const MethodInfo *m;
            while ((m = p_class_get_methods(best.klass, &it))) {
                uint32_t flags = p_method_get_flags ? p_method_get_flags(m, NULL) : 0;
                if (!(flags & 0x0010)) continue;
                if (p_method_get_param_count(m) != 0) continue;
                NSString *low = [@(p_method_get_name(m)) lowercaseString];
                if ([low containsString:@"main"] || [low containsString:@"local"] || [low containsString:@"self"]) {
                    mi_local = (MethodInfo *)m; break;
                }
            }
            mi_attack = NULL;
            it = NULL;
            while ((m = p_class_get_methods(best.klass, &it))) {
                uint32_t flags = p_method_get_flags ? p_method_get_flags(m, NULL) : 0;
                if (flags & 0x0010) continue;
                if (p_method_get_param_count(m) != 1) continue;
                NSString *low = [@(p_method_get_name(m)) lowercaseString];
                BOOL named = [low containsString:@"attack"] || [low containsString:@"skill"] ||
                             [low containsString:@"cast"] || [low containsString:@"hit"];
                if (!named) continue;
                const Il2CppType *pt = p_method_get_param(m, 0);
                const char *pn = pt ? p_type_get_name(pt) : NULL;
                if (pn && strstr(pn, best.fullName.lastPathComponent.UTF8String)) {
                    mi_attack = (MethodInfo *)m; break;
                }
            }
        }
        g_ready = YES;
        panelRefreshNow()；
    });
}

#pragma mark - 投影与实例数据

static CGSize unityScreenSize(void) {
    CGSize s = CGSizeZero;
    if (!mi_screenW || !mi_screenH) return s;
    Il2CppObject *a = p_runtime_invoke(mi_screenW, NULL, NULL, NULL);
    Il2CppObject *b = p_runtime_invoke(mi_screenH, NULL, NULL, NULL);
    if (a) s.width = *(int *)p_object_unbox(a);
    if (b) s.height = *(int *)p_object_unbox(b);
    return s;
}

static BOOL project(Il2CppObject *o, CGPoint *out) {
    if (!o || !mi_getTransform || !mi_getPosition || !mi_getMain || !mi_w2s || !cls_v3) return NO;
    Il2CppObject *tr = p_runtime_invoke(mi_getTransform, o, NULL, NULL);
    if (!tr) return NO;
    Il2CppObject *boxedPos = p_runtime_invoke(mi_getPosition, tr, NULL, NULL);
    if (!boxedPos) return NO;
    V3 wp = *(V3 *)p_object_unbox(boxedPos);
    Il2CppObject *cam = p_runtime_invoke(mi_getMain, NULL, NULL, NULL);
    if (!cam) return NO;
    Il2CppObject *arg = p_value_box(cls_v3, &wp);
    void *args[1] = { arg };
    Il2CppObject *res = p_runtime_invoke(mi_w2s, cam, args, NULL);
    if (!res) return NO;
    V3 sp = *(V3 *)p_object_unbox(res);
    if (sp.z < 0) return NO;
    out->x = sp.x;
    out->y = sp.y;
    return YES;
}

typedef struct { CGRect rect; float ratio; BOOL local; BOOL enemy; BOOL hasHp; } SBBox;

#pragma mark - 视图

@interface SBOverlay : UIView
@property (nonatomic, strong) NSArray *boxes;
@property (nonatomic, assign) CGPoint lock;
@property (nonatomic, assign) BOOL hasLock;
@end

@implementation SBOverlay
- (void)drawRect:(CGRect)rect {
    if (!g_esp) return;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    for (NSValue *v in self.boxes) {
        SBBox b;
        [v getValue:&b];
        UIColor *c = b.local ? [UIColor colorWithRed:0.3 green:0.7 blue:1 alpha:1]
                             : (b.enemy ? [UIColor redColor] : [UIColor greenColor]);
        CGContextSetStrokeColorWithColor(ctx, c.CGColor);
        CGContextSetLineWidth(ctx, 2);
        CGContextStrokeRect(ctx, b.rect);
        if (b.hasHp) {
            CGRect bg = CGRectMake(b.rect.origin.x, b.rect.origin.y - 8, b.rect.size.width, 4);
            CGContextSetFillColorWithColor(ctx, [UIColor blackColor].CGColor);
            CGContextFillRect(ctx, bg);
            CGRect bar = CGRectMake(bg.origin.x, bg.origin.y, bg.size.width * b.ratio, 4);
            CGContextSetFillColorWithColor(ctx, [UIColor greenColor].CGColor);
            CGContextFillRect(ctx, bar);
        }
    }
    if (self.hasLock) {
        CGContextSetStrokeColorWithColor(ctx, [UIColor yellowColor].CGColor);
        CGContextSetLineWidth(ctx, 2);
        CGContextStrokeEllipseInRect(ctx, CGRectMake(self.lock.x - 24, self.lock.y - 24, 48, 48));
    }
}
@end

@interface SBPanel : UIView
@property (nonatomic, strong) UIButton *espBtn, *hpBtn, *aimBtn, *diagBtn;
@property (nonatomic, strong) UITextView *diag;
- (void)refresh;
@end

static SBPanel *g_panel;
static SBOverlay *g_overlay;

@implementation SBPanel
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
        self.layer.cornerRadius = 12;
        CGFloat y = 10;
        _espBtn = [self btn:@"透视" y:y]; y += 42;
        _hpBtn  = [self btn:@"锁血" y:y]; y += 42;
        _aimBtn = [self btn:@"自瞄" y:y]; y += 42;
        _diagBtn = [self btn:@"诊断" y:y];
        _diag = [[UITextView alloc] initWithFrame:CGRectZero];
        _diag.backgroundColor = [UIColor colorWithWhite:0 alpha:0.85];
        _diag.textColor = [UIColor whiteColor];
        _diag.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
        _diag.editable = NO;
        _diag.selectable = YES;
        _diag.hidden = YES;
        _diag.layer.cornerRadius = 10;
        [self addSubview:_diag];
        [self refresh];
    }
    return self;
}

- (UIButton *)btn:(NSString *)t y:(CGFloat)y {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = CGRectMake(8, y, 104, 36);
    [b setTitle:t forState:UIControlStateNormal];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    b.backgroundColor = UIColor.darkGrayColor;
    b.layer.cornerRadius = 8;
    [b addTarget:self action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:b];
    return b;
}

- (void)tap:(UIButton *)b {
    if (b == _espBtn) g_esp = !g_esp;
    else if (b == _hpBtn) g_lockHp = !g_lockHp;
    else if (b == _aimBtn) g_aim = !g_aim;
    else {
        _diag.hidden = !_diag.hidden;
        _diag.frame = CGRectMake(self.bounds.size.width + 8, 0, 320, 420);
        [self.superview bringSubviewToFront:self];
    }
    [self refresh];
    [g_overlay setNeedsDisplay];
}

- (void)refresh {
    _espBtn.backgroundColor = g_esp ? UIColor.systemGreenColor : UIColor.darkGrayColor;
    _hpBtn.backgroundColor  = g_lockHp ? UIColor.systemGreenColor : UIColor.darkGrayColor;
    _aimBtn.backgroundColor = g_aim ? UIColor.systemGreenColor : UIColor.darkGrayColor;
    NSMutableString *s = [NSMutableString string];
    if (!g_ready) [s appendString:@"扫描中...\n"];
    else if (!g_winner) [s appendString:@"未找到候选类\n点此查看列表\n"];
    else {
        [s appendFormat:@"类: %@\n实例: %d\n血量: %s / %s\n阵营: %s\n本地方法: %s\n攻击方法: %s\n",
            g_winner.fullName, g_winner.instCount,
            g_winner.hp ? p_field_get_name(g_winner.hp) : "-",
            g_winner.maxHp ? p_field_get_name(g_winner.maxHp) : "-",
            g_winner.camp ? p_field_get_name(g_winner.camp) : "-",
            mi_local ? "-有-" : "-无-",
            mi_attack ? "-有-" : "-无-"];
    }
    [s appendString:@"\n候选:\n"];
    int i = 0;
    for (Cand *c in g_cands) {
        if (++i > 12) break;
        [s appendFormat:@"%d. %@ s=%d n=%d [%@]\n", i, c.fullName, c.score, c.instCount, c.fieldNames];
    }
    _diag.text = s;
}

- (void)drag:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:self.superview];
    self.center = CGPointMake(self.center.x + t.x, self.center.y + t.y);
    [g setTranslation:CGPointZero inView:self.superview];
}
@end
static void panelRefreshNow(void) { if (g_panel) [g_panel refresh]; }

#pragma mark - 主循环

static void tickFrame(void) {
    @try {
        if (!g_ready || !g_winner) { if (g_panel) [g_panel refresh]; return; }
        if (g_esp) [g_overlay setNeedsDisplay];

        NSArray *objs = instancesOf(g_winner.klass);
        if (!objs.count) return;

        CGSize us = unityScreenSize();
        CGRect b = g_overlay.bounds;
        CGFloat sx = us.width > 0 ? b.size.width / us.width : 1;
        CGFloat sy = us.height > 0 ? b.size.height / us.height : 1;

        NSMutableArray *pts = [NSMutableArray arrayWithCapacity:objs.count];
        for (NSValue *v in objs) {
            CGPoint p = CGPointMake(-9999, -9999);
            CGPoint sp;
            if (project(v.pointerValue, &sp))
                p = CGPointMake(sp.x * sx, b.size.height - sp.y * sy);
            [pts addObject:[NSValue valueWithCGPoint:p]];
        }

        NSInteger localIdx = -1;
        CGFloat best = 1e12;
        CGPoint mid = CGPointMake(b.size.width / 2, b.size.height / 2);
        for (NSUInteger i = 0; i < pts.count; i++) {
            CGPoint p = [pts[i] CGPointValue];
            if (p.x < -1000) continue;
            CGFloat d = hypot(p.x - mid.x, p.y - mid.y);
            if (d < best) { best = d; localIdx = i; }
        }

        NSMutableArray *boxes = [NSMutableArray array];
        CGPoint lock = CGPointZero;
        CGFloat lockD = 1e12;
        BOOL hasLock = NO;

        for (NSUInteger i = 0; i < objs.count; i++) {
            CGPoint p = [pts[i] CGPointValue];
            if (p.x < -1000) continue;
            Il2CppObject *o = [objs[i] pointerValue];
            SBBox bx;
            bx.local = ((NSInteger)i == localIdx);
            bx.enemy = !bx.local;
            bx.hasHp = (g_winner.hp && g_winner.maxHp);
            bx.ratio = 0;
            if (bx.hasHp) {
                float hp = fget(o, g_winner.hp), mx = fget(o, g_winner.maxHp);
                bx.ratio = (mx > 0) ? MAX(0, MIN(1, hp / mx)) : 0;
            }
            bx.rect = CGRectMake(p.x - 32, p.y - 128, 64, 128);
            [boxes addObject:[NSValue valueWithBytes:&bx objCType:@encode(SBBox)]];
            if (bx.enemy) {
                CGFloat d = hypot(p.x - mid.x, p.y - mid.y);
                if (d < lockD) { lockD = d; lock = p; hasLock = YES; }
            }
        }
        g_overlay.boxes = boxes;
        g_overlay.hasLock = g_aim && hasLock;
        g_overlay.lock = lock;

        if (localIdx >= 0) {
            Il2CppObject *me = [objs[localIdx] pointerValue];
            if (mi_local) {
                Il2CppObject *r = @try { p_runtime_invoke(mi_local, NULL, NULL, NULL); } @catch (...) { NULL };
                if (r) me = r;
            }
            if (g_lockHp && g_winner.hp && g_winner.maxHp) {
                fset(me, g_winner.hp, fget(me, g_winner.maxHp));
            }
            if (g_aim && hasLock && mi_attack && lockD < 320) {
                NSTimeInterval now = CACurrentMediaTime();
                if (now - g_lastAtk > 0.9) {
                    g_lastAtk = now;
                    for (NSUInteger i = 0; i < objs.count; i++) {
                        CGPoint p = [pts[i] CGPointValue];
                        if (fabs(p.x - lock.x) < 1 && fabs(p.y - lock.y) < 1) {
                            void *args[1] = { [objs[i] pointerValue] };
                            @try { p_runtime_invoke(mi_attack, me, args, NULL); } @catch (...) {}
                            break;
                        }
                    }
                }
            }
        }
    } @catch (...) {}
}



@interface Ticker : NSObject
@end
@implementation Ticker
- (void)tick { tickFrame(); }
@end

static UIWindow *mainWindow(void) {
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) if (w.isKeyWindow) return w;
    }
    return UIApplication.sharedApplication.windows.firstObject;
}

static void installUI(void) {
    UIWindow *win = mainWindow();
    if (!win) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ installUI(); });
        return;
    }
    g_overlay = [[SBOverlay alloc] initWithFrame:win.bounds];
    g_overlay.backgroundColor = UIColor.clearColor;
    g_overlay.userInteractionEnabled = NO;
    g_overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [win addSubview:g_overlay];

    g_panel = [[SBPanel alloc] initWithFrame:CGRectMake(20, 80, 120, 180)];
    [g_panel addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:g_panel action:@selector(drag:)]];
    [win addSubview:g_panel];

    Ticker *tk = [Ticker new];
    CADisplayLink *link = [CADisplayLink displayLinkWithTarget:tk selector:@selector(tick)];
    link.preferredFrameRateRange = CAFrameRateRangeMake(15, 30, 30);
    [link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    objc_setAssociatedObject(win, "hok_ticker", tk, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

__attribute__((constructor))
static void hok_entry(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!loadIL2CPP()) {
            NSLog(@"[HoK] il2cpp 符号未找到");
            return;
        }
        installUI();
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            int tries = 0;
            while (tries++ < 20) {
                if (p_domain_get() && resolveUnity()) break;
                usleep(500 * 1000);
            }
            if (p_domain_get() && resolveUnity()) scanMetadata();
        });
    });
}
