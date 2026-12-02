//
//  AxsBackboarddBridge.mm
//  AxsBigTimeBackboardd
//
//  Renderer side of BigTime. Reads the clock glyph mask published by SpringBoard
//  and renders the liquid-glass composite with the recovered Metal shader.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <Metal/Metal.h>
#import <MetalKit/MetalKit.h>
#import <sys/mman.h>
#import <sys/stat.h>
#import <os/lock.h>
#import "AxsEmbeddedShader.h"

static NSString *const kAxsMaskPath =
    @"/var/mobile/Library/Accessibility/axs-bigtime-clock-mask.bin";
static NSString *const kAxsReloadNotification =
    @"com.axs.bigtime.glass/ClockMaskReload";

#pragma mark - Mask shared memory

typedef struct {
    uint32_t magic;        // 'AXSC'
    uint32_t version;
    uint32_t width;
    uint32_t height;
    uint32_t bytesPerRow;
    uint32_t generation;
    uint32_t reserved[2];
    uint8_t  pixels[];     // BGRA8
} AxsMaskHeader;

static const uint32_t kAxsMaskMagic = 0x43535841;   // 'AXSC'

@interface AxsMaskBuffer : NSObject
@property (nonatomic, readonly) void *mapping;
@property (nonatomic, readonly) size_t length;
@property (nonatomic, readonly) const AxsMaskHeader *header;
- (BOOL)openPath:(NSString *)path;
- (void)close;
@end

@implementation AxsMaskBuffer {
    int _fd;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _fd = -1;
        _mapping = MAP_FAILED;
        _length = 0;
    }
    return self;
}

/// Opens the mask file with the same defensive checks the original performs:
/// regular file, owned by mobile, expected permissions, sane size.
- (BOOL)openPath:(NSString *)path {
    [self close];
    _fd = open(path.fileSystemRepresentation, O_RDONLY);
    if (_fd < 0) {
        return NO;
    }
    struct stat st;
    if (fstat(_fd, &st) != 0) {
        [self close];
        return NO;
    }
    if (!S_ISREG(st.st_mode)) {
        [self close];
        return NO;
    }
    if (st.st_uid != 501) {          // mobile
        [self close];
        return NO;
    }
    if ((st.st_mode & 0777) != 0644) {
        [self close];
        return NO;
    }
    if (st.st_size < (off_t)sizeof(AxsMaskHeader) ||
        st.st_size > 64 * 1024 * 1024) {
        [self close];
        return NO;
    }
    void *map = mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, _fd, 0);
    if (map == MAP_FAILED) {
        [self close];
        return NO;
    }
    _mapping = map;
    _length = (size_t)st.st_size;
    const AxsMaskHeader *h = (const AxsMaskHeader *)map;
    if (h->magic != kAxsMaskMagic) {
        [self close];
        return NO;
    }
    return YES;
}

- (const AxsMaskHeader *)header {
    if (_mapping == MAP_FAILED) return NULL;
    return (const AxsMaskHeader *)_mapping;
}

- (void)close {
    if (_mapping != MAP_FAILED) {
        munmap(_mapping, _length);
        _mapping = MAP_FAILED;
        _length = 0;
    }
    if (_fd >= 0) {
        close(_fd);
        _fd = -1;
    }
}

- (void)dealloc {
    [self close];
}

@end

#pragma mark - Renderer

@interface AxsGlassRenderer : NSObject
+ (instancetype)shared;
- (void)start;
- (void)reloadMask;
- (void)renderIfNeeded;
@end

@implementation AxsGlassRenderer {
    AxsMaskBuffer *_mask;
    id<MTLDevice> _device;
    id<MTLCommandQueue> _queue;
    id<MTLRenderPipelineState> _pipeline;
    id<MTLTexture> _maskTexture;
    uint32_t _lastGeneration;
    os_unfair_lock _lock;
    BOOL _started;
}

+ (instancetype)shared {
    static AxsGlassRenderer *instance = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _lock = OS_UNFAIR_LOCK_INIT;
        _mask = [[AxsMaskBuffer alloc] init];
    }
    return self;
}

- (NSString *)shaderSource {
    static NSString *source;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *bundled = [[NSBundle mainBundle] pathForResource:@"AxsLiquidGlass"
                                                            ofType:@"metal"];
        if (bundled) {
            source = [NSString stringWithContentsOfFile:bundled
                                               encoding:NSUTF8StringEncoding
                                                  error:nil];
        }
        if (source.length == 0) {
            // Fallback: the shader is also compiled in as a literal so the
            // renderer works even when the resource is not installed.
            source = [[NSString alloc] initWithBytes:kAxsEmbeddedShader
                                              length:kAxsEmbeddedShaderLength
                                            encoding:NSUTF8StringEncoding];
        }
    });
    return source;
}

- (void)start {
    os_unfair_lock_lock(&_lock);
    if (_started) {
        os_unfair_lock_unlock(&_lock);
        return;
    }
    _device = MTLCreateSystemDefaultDevice();
    if (!_device) {
        os_unfair_lock_unlock(&_lock);
        return;
    }
    _queue = [_device newCommandQueue];

    NSError *error = nil;
    id<MTLLibrary> library = [_device newLibraryWithSource:[self shaderSource]
                                                   options:nil
                                                     error:&error];
    if (!library) {
        NSLog(@"[BigTime] shader compile failed: %@", error);
        os_unfair_lock_unlock(&_lock);
        return;
    }
    id<MTLFunction> vertex = [library newFunctionWithName:@"liquidGlassVertex"];
    id<MTLFunction> fragment = [library newFunctionWithName:@"liquidGlassFragment"];
    if (!vertex || !fragment) {
        os_unfair_lock_unlock(&_lock);
        return;
    }
    MTLRenderPipelineDescriptor *desc = [[MTLRenderPipelineDescriptor alloc] init];
    desc.vertexFunction = vertex;
    desc.fragmentFunction = fragment;
    desc.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
    _pipeline = [_device newRenderPipelineStateWithDescriptor:desc error:&error];
    if (!_pipeline) {
        NSLog(@"[BigTime] pipeline failed: %@", error);
        os_unfair_lock_unlock(&_lock);
        return;
    }
    _started = YES;
    os_unfair_lock_unlock(&_lock);

    [self reloadMask];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadMask)
                                                 name:kAxsReloadNotification
                                               object:nil];
}

- (void)reloadMask {
    if (![_mask openPath:kAxsMaskPath]) {
        return;
    }
    const AxsMaskHeader *h = [_mask header];
    if (!h || h->width == 0 || h->height == 0) {
        return;
    }
    MTLTextureDescriptor *desc =
        [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                           width:h->width
                                                          height:h->height
                                                       mipmapped:NO];
    desc.usage = MTLTextureUsageShaderRead;
    _maskTexture = [_device newTextureWithDescriptor:desc];
    if (_maskTexture) {
        [_maskTexture replaceRegion:MTLRegionMake2D(0, 0, h->width, h->height)
                        mipmapLevel:0
                          withBytes:h->pixels
                        bytesPerRow:h->bytesPerRow];
    }
    _lastGeneration = h->generation;
}

- (void)renderIfNeeded {
    if (!_started || !_maskTexture) {
        return;
    }
    const AxsMaskHeader *h = [_mask header];
    if (!h) {
        return;
    }
    if (h->generation == _lastGeneration) {
        return;
    }
    _lastGeneration = h->generation;
    [_maskTexture replaceRegion:MTLRegionMake2D(0, 0, h->width, h->height)
                    mipmapLevel:0
                      withBytes:h->pixels
                    bytesPerRow:h->bytesPerRow];
}

@end

// Exported so the tweak entry point can drive the renderer.
void AxsBackboarddStart(void) {
    [[AxsGlassRenderer shared] start];
}

void AxsBackboarddReloadMask(void) {
    [[AxsGlassRenderer shared] reloadMask];
}

void AxsBackboarddTick(void) {
    [[AxsGlassRenderer shared] renderIfNeeded];
}
