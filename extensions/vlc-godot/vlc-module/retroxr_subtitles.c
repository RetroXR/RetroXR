// A libVLC module (Windows and Linux): subtitles on a video the graphics card decodes.
//
// libVLC 3 draws a subtitle onto a picture before it copies that out of video memory, and has no
// module that can draw on one still in there: the subtitle was lost, with nothing but a line in
// VLC's log. This one takes the job ("video blending", for the card's own formats) and only keeps
// what it was given. Once the picture is in our planes, VlcPlayer calls retroxr_subtitles_draw()
// and libVLC's own blender does the drawing: a subtitle looks as it does on a software picture.
//
// Everything here happens on the video output's thread, one per player: blend, copy out, draw.
//
// Windows: built by Tools/build_vlc_module_windows.sh into RetroXR/vlc-godot/plugins/video_filter/ and
// committed, as the rest of that folder is. Linux: built with the extension (SConscript) against the
// system's libVLC, into RetroXR/vlc-godot/linux/plugins/video_filter/, and not committed.

#ifdef _WIN32
#include <windows.h>
#define EXPORT __declspec(dllexport)
#else
#include <pthread.h>
#include <stdlib.h>
#define EXPORT __attribute__((visibility("default")))
#endif

#include <vlc_common.h>
#include <vlc_filter.h>
#include <vlc_picture.h>
#include <vlc_plugin.h>

#define MOST_REGIONS 32

typedef struct
{
    picture_t *picture;
    video_format_t format; // a DVD's subtitle has its colors in here
    int x, y, alpha;
} region_t;

typedef struct player_t
{
    struct player_t *next;
    void *key; // the VlcPlayer
    const picture_t *onto;
    mtime_t date;
    region_t regions[MOST_REGIONS];
    int count;
    vlc_object_t *parent;
    filter_t *blend; // libVLC's
} player_t;

#ifdef _WIN32
static SRWLOCK s_lock = SRWLOCK_INIT;
static void lock_players(void)
{
    AcquireSRWLockExclusive(&s_lock);
}
static void unlock_players(void)
{
    ReleaseSRWLockExclusive(&s_lock);
}
#else
static pthread_mutex_t s_lock = PTHREAD_MUTEX_INITIALIZER;
static void lock_players(void)
{
    pthread_mutex_lock(&s_lock);
}
static void unlock_players(void)
{
    pthread_mutex_unlock(&s_lock);
}
#endif
static player_t *s_players;

static player_t *find(void *key, bool make)
{
    lock_players();
    player_t *p = s_players;
    while (p != NULL && p->key != key)
    {
        p = p->next;
    }
    if (p == NULL && make && (p = calloc(1, sizeof(*p))) != NULL)
    {
        p->key = key;
        p->next = s_players;
        s_players = p;
    }
    unlock_players();
    return p;
}

static void drop_regions(player_t *p)
{
    for (int i = 0; i < p->count; i++)
    {
        picture_Release(p->regions[i].picture);
        video_format_Clean(&p->regions[i].format);
    }
    p->count = 0;
}

static void Keep(filter_t *filter, picture_t *onto, const picture_t *region, int x, int y, int alpha)
{
    player_t *p = find(var_InheritAddress(filter, "vmem-data"), true);
    if (p == NULL)
    {
        return;
    }
    if (p->onto != onto || p->date != onto->date)
    {
        drop_regions(p); // of a picture that was never shown
    }
    p->onto = onto;
    p->date = onto->date;
    p->parent = filter->obj.parent;
    if (p->count == MOST_REGIONS)
    {
        return;
    }
    region_t *r = &p->regions[p->count];
    if (video_format_Copy(&r->format, &filter->fmt_in.video) != VLC_SUCCESS)
    {
        return;
    }
    r->picture = picture_Hold((picture_t *)region);
    r->x = x;
    r->y = y;
    r->alpha = alpha;
    p->count++;
}

/// The subtitles of the picture that is now in `planes`, drawn on it. How many there were.
EXPORT int retroxr_subtitles_draw(void *key, const char *chroma, unsigned width, unsigned height, void *const *planes,
                                  const unsigned *pitches, const unsigned *lines)
{
    player_t *p = find(key, false);
    if (p == NULL || p->count == 0)
    {
        return 0;
    }
    video_format_t format;
    video_format_Init(&format, 0);
    video_format_Setup(&format, VLC_FOURCC(chroma[0], chroma[1], chroma[2], chroma[3]), width, height, width, height, 1,
                       1);
    picture_resource_t resource = {0};
    for (int i = 0; i < PICTURE_PLANE_MAX; i++)
    {
        resource.p[i].p_pixels = planes[i];
        resource.p[i].i_pitch = pitches[i];
        resource.p[i].i_lines = lines[i];
    }
    int drawn = 0;
    picture_t *onto = picture_NewFromResource(&format, &resource);
    if (onto != NULL)
    {
        if (p->blend != NULL && p->blend->fmt_out.video.i_chroma != format.i_chroma)
        {
            filter_DeleteBlend(p->blend);
            p->blend = NULL;
        }
        if (p->blend == NULL)
        {
            p->blend = filter_NewBlend(p->parent, &format);
        }
        for (int i = 0; i < p->count && p->blend != NULL; i++)
        {
            const region_t *r = &p->regions[i];
            if (filter_ConfigureBlend(p->blend, width, height, &r->format) == VLC_SUCCESS &&
                filter_Blend(p->blend, onto, r->x, r->y, r->picture, r->alpha) == VLC_SUCCESS)
            {
                drawn++;
            }
        }
        picture_Release(onto);
    }
    drop_regions(p);
    return drawn;
}

/// The player's video output is closing.
EXPORT void retroxr_subtitles_forget(void *key)
{
    lock_players();
    player_t **at = &s_players;
    while (*at != NULL && (*at)->key != key)
    {
        at = &(*at)->next;
    }
    player_t *p = *at;
    if (p != NULL)
    {
        *at = p->next;
    }
    unlock_players();
    if (p == NULL)
    {
        return;
    }
    drop_regions(p);
    if (p->blend != NULL)
    {
        filter_DeleteBlend(p->blend);
    }
    free(p);
}

static int Open(vlc_object_t *object)
{
    filter_t *filter = (filter_t *)object;
    switch (filter->fmt_out.video.i_chroma)
    {
#ifdef _WIN32
    case VLC_CODEC_D3D11_OPAQUE:
    case VLC_CODEC_D3D11_OPAQUE_10B:
    case VLC_CODEC_D3D9_OPAQUE:
    case VLC_CODEC_D3D9_OPAQUE_10B:
#else
    case VLC_CODEC_VAAPI_420:
    case VLC_CODEC_VAAPI_420_10BPP:
#endif
        break;
    default:
        return VLC_EGENERIC; // libVLC's own can
    }
    if (var_InheritAddress(filter, "vmem-data") == NULL)
    {
        return VLC_EGENERIC; // not one of ours
    }
    filter->pf_video_blend = Keep;
    return VLC_SUCCESS;
}

static void Close(vlc_object_t *object)
{
    (void)object; // what is kept outlives a change of the subtitle's own format; retroxr_subtitles_forget() ends it
}

vlc_module_begin() set_description("Subtitles on pictures in video memory, for RetroXR")
    set_capability("video blending", 10) set_callbacks(Open, Close) vlc_module_end()
