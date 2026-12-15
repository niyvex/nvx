/*
 * H.264 decoder on the Exynos4 MFC v5, output converted by the FIMC m2m.
 * Validated stand-alone in run13/run14 (mfc-fimc-test): 720p 32 fps, frames
 * bit-exact against ffmpeg.
 * SPDX-License-Identifier: Apache-2.0
 */
//#define LOG_NDEBUG 0
#define LOG_TAG "SoftMfcH264"
#include <utils/Log.h>

#include "SoftMfcH264.h"

#include <errno.h>
#include <fcntl.h>
#include <linux/videodev2.h>
#include <poll.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

#include <media/stagefright/foundation/ADebug.h>
#include <media/stagefright/MediaDefs.h>

namespace android {

static const CodecProfileLevel kProfileLevels[] = {
    { OMX_VIDEO_AVCProfileBaseline, OMX_VIDEO_AVCLevel4 },
    { OMX_VIDEO_AVCProfileMain,     OMX_VIDEO_AVCLevel4 },
    { OMX_VIDEO_AVCProfileHigh,     OMX_VIDEO_AVCLevel4 },
};

#define OUT_T V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE
#define CAP_T V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE
static const size_t kInSize = 1 << 20;

static int xioctl(int fd, unsigned long op, void *arg) {
    int r;
    do r = ioctl(fd, op, arg); while (r < 0 && errno == EINTR);
    return r;
}

static int findNode(const char *driver, const char *card) {
    for (int i = 0; i < 16; i++) {
        char path[32];
        snprintf(path, sizeof(path), "/dev/video%d", i);
        int fd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) continue;
        v4l2_capability c;
        memset(&c, 0, sizeof(c));
        if (!xioctl(fd, VIDIOC_QUERYCAP, &c) && strstr((char *)c.driver, driver) &&
            (!card || strstr((char *)c.card, card)) &&
            (c.device_caps & V4L2_CAP_VIDEO_M2M_MPLANE)) {
            ALOGI("using %s (%s)", path, c.card);
            return fd;
        }
        close(fd);
    }
    ALOGE("no %s node", driver);
    return -1;
}

static void initBuf(v4l2_buffer *b, v4l2_plane *p, uint32_t type, uint32_t mem,
                    unsigned idx, unsigned n) {
    memset(p, 0, VIDEO_MAX_PLANES * sizeof(*p));
    memset(b, 0, sizeof(*b));
    b->type = type; b->memory = mem; b->index = idx; b->length = n; b->m.planes = p;
}

SoftMfcH264::SoftMfcH264(const char *name, const OMX_CALLBACKTYPE *callbacks,
                         OMX_PTR appData, OMX_COMPONENTTYPE **component)
    : SoftVideoDecoderOMXComponent(name, "video_decoder.avc", OMX_VIDEO_CodingAVC,
            kProfileLevels, sizeof(kProfileLevels) / sizeof(kProfileLevels[0]), 320, 240, callbacks, appData, component),
      mEos(RUNNING), mMfc(-1), mFimc(-1), mStreaming(false), mCapReady(false),
      mFailed(false), mCapCount(0), mW(0), mH(0), mCodedW(0), mCodedH(0),
      mNeedCsd(false), mSawLast(false), mCapFailed(false), mUserPtr(false) {
    memset(mInMap, 0, sizeof(mInMap));
    memset(mFimcMap, 0, sizeof(mFimcMap));
    initPorts(kNumInput, kInSize, kNumOutput, MEDIA_MIMETYPE_VIDEO_AVC);
    if (!openDecoder()) mFailed = true;
}

SoftMfcH264::~SoftMfcH264() { closeDecoder(); }

bool SoftMfcH264::openDecoder() {
    mMfc = findNode("s5p-mfc", "dec");
    if (mMfc < 0) return false;
    v4l2_format f;
    memset(&f, 0, sizeof(f));
    f.type = OUT_T;
    f.fmt.pix_mp.pixelformat = V4L2_PIX_FMT_H264;
    f.fmt.pix_mp.num_planes = 1;
    f.fmt.pix_mp.plane_fmt[0].sizeimage = kInSize;
    if (xioctl(mMfc, VIDIOC_S_FMT, &f)) { ALOGE("MFC S_FMT %d", errno); return false; }
    v4l2_requestbuffers rq;
    memset(&rq, 0, sizeof(rq));
    rq.count = kMfcOut; rq.type = OUT_T; rq.memory = V4L2_MEMORY_MMAP;
    if (xioctl(mMfc, VIDIOC_REQBUFS, &rq) || rq.count < kMfcOut) { ALOGE("MFC REQBUFS out"); return false; }
    for (unsigned i = 0; i < kMfcOut; i++) {
        v4l2_buffer b; v4l2_plane p[VIDEO_MAX_PLANES];
        initBuf(&b, p, OUT_T, V4L2_MEMORY_MMAP, i, 1);
        if (xioctl(mMfc, VIDIOC_QUERYBUF, &b)) return false;
        mInLen[i] = p[0].length;
        mInMap[i] = (uint8_t *)mmap(NULL, p[0].length, PROT_READ | PROT_WRITE, MAP_SHARED,
                                    mMfc, p[0].m.mem_offset);
        if (mInMap[i] == MAP_FAILED) { mInMap[i] = NULL; return false; }
        mInBusy[i] = false;
    }
    mNeedCsd = !mCsd.empty();
    return true;
}

void SoftMfcH264::closeDecoder() {
    if (mFimc >= 0) {
        for (int k = 0; k < 3; k++)
            if (mFimcMap[k]) { if (mUserPtr) free(mFimcMap[k]); else munmap(mFimcMap[k], mFimcLen[k]); }
        close(mFimc);
    }
    memset(mFimcMap, 0, sizeof(mFimcMap));
    mFimc = -1;
    for (unsigned i = 0; i < mCapCount; i++)
        for (int k = 0; k < 2; k++) close(mCapFd[i][k]);
    mCapCount = 0;
    if (mMfc >= 0) {
        for (unsigned i = 0; i < kMfcOut; i++)
            if (mInMap[i]) munmap(mInMap[i], mInLen[i]);
        close(mMfc);
    }
    memset(mInMap, 0, sizeof(mInMap));
    mMfc = -1;
    mStreaming = mCapReady = mCapFailed = false;
    mReady.clear();
    mSawLast = false;
}

bool SoftMfcH264::setupCapture() {
    v4l2_format f;
    memset(&f, 0, sizeof(f));
    f.type = CAP_T;
    if (mCapFailed) return false;
    if (xioctl(mMfc, VIDIOC_G_FMT, &f)) return false;  // header not parsed yet
    mCapFailed = true;   // cleared at the end; any early return below is a hard failure
    v4l2_pix_format_mplane cp = f.fmt.pix_mp;
    mCodedW = cp.width; mCodedH = cp.height;
    v4l2_crop crop;
    memset(&crop, 0, sizeof(crop));
    crop.type = CAP_T;
    if (!xioctl(mMfc, VIDIOC_G_CROP, &crop) && crop.c.width && crop.c.height) {
        mW = crop.c.width; mH = crop.c.height;
    } else {
        mW = cp.width; mH = cp.height;
    }
    v4l2_control mn;
    memset(&mn, 0, sizeof(mn));
    mn.id = V4L2_CID_MIN_BUFFERS_FOR_CAPTURE;
    if (xioctl(mMfc, VIDIOC_G_CTRL, &mn) || mn.value <= 0) return false;
    v4l2_requestbuffers rq;
    memset(&rq, 0, sizeof(rq));
    rq.count = mn.value + 3; rq.type = CAP_T; rq.memory = V4L2_MEMORY_MMAP;
    if (xioctl(mMfc, VIDIOC_REQBUFS, &rq) || rq.count > kMaxCap) { ALOGE("MFC REQBUFS cap"); return false; }
    mCapCount = rq.count;
    for (unsigned i = 0; i < mCapCount; i++) {
        v4l2_buffer b; v4l2_plane p[VIDEO_MAX_PLANES];
        initBuf(&b, p, CAP_T, V4L2_MEMORY_MMAP, i, 2);
        if (xioctl(mMfc, VIDIOC_QUERYBUF, &b)) return false;
        for (unsigned k = 0; k < 2; k++) {
            v4l2_exportbuffer ex;
            memset(&ex, 0, sizeof(ex));
            ex.type = CAP_T; ex.index = i; ex.plane = k; ex.flags = O_CLOEXEC;
            if (xioctl(mMfc, VIDIOC_EXPBUF, &ex)) { ALOGE("EXPBUF %d", errno); return false; }
            mCapFd[i][k] = ex.fd;
            mCapLen[i][k] = p[k].length;
        }
        if (xioctl(mMfc, VIDIOC_QBUF, &b)) return false;
    }
    int t = CAP_T;
    if (xioctl(mMfc, VIDIOC_STREAMON, &t)) return false;

    mFimc = findNode("exynos4-fimc", NULL);
    if (mFimc < 0) return false;
    memset(&f, 0, sizeof(f));
    f.type = OUT_T;
    f.fmt.pix_mp = cp;
    f.fmt.pix_mp.pixelformat = V4L2_PIX_FMT_NV12MT;
    if (xioctl(mFimc, VIDIOC_S_FMT, &f)) { ALOGE("FIMC S_FMT out %d", errno); return false; }
    v4l2_selection sel;
    memset(&sel, 0, sizeof(sel));
    sel.type = V4L2_BUF_TYPE_VIDEO_OUTPUT;
    sel.target = V4L2_SEL_TGT_CROP;
    sel.r.width = mW; sel.r.height = mH;
    xioctl(mFimc, VIDIOC_S_SELECTION, &sel);
    memset(&f, 0, sizeof(f));
    f.type = CAP_T;
    f.fmt.pix_mp.width = mW;
    f.fmt.pix_mp.height = mH;
    f.fmt.pix_mp.pixelformat = V4L2_PIX_FMT_YUV420M;
    f.fmt.pix_mp.num_planes = 3;
    if (xioctl(mFimc, VIDIOC_S_FMT, &f)) { ALOGE("FIMC S_FMT cap %d", errno); return false; }
    if (f.fmt.pix_mp.width != mW || f.fmt.pix_mp.height != mH)
        ALOGW("FIMC adjusted %ux%u -> %ux%u", mW, mH, f.fmt.pix_mp.width, f.fmt.pix_mp.height);
    for (int k = 0; k < 3; k++) mFimcStride[k] = f.fmt.pix_mp.plane_fmt[k].bytesperline;
    memset(&rq, 0, sizeof(rq));
    rq.count = mCapCount; rq.type = OUT_T; rq.memory = V4L2_MEMORY_DMABUF;
    if (xioctl(mFimc, VIDIOC_REQBUFS, &rq)) return false;
    // nvx0.9.18: FIMC writes the converted frame into page-aligned memory we
    // allocate ourselves (USERPTR, mapped through the FIMC SysMMU). That
    // memory is cached, so the per-frame CPU copy is fast; vb2 does the cache
    // maintenance at DQBUF. The MMAP buffer of FIMC is uncached (run17: copy
    // took 15 ms/frame at 720p). Falls back to MMAP if USERPTR is refused.
    memset(&rq, 0, sizeof(rq));
    rq.count = 1; rq.type = CAP_T; rq.memory = V4L2_MEMORY_USERPTR;
    mUserPtr = !xioctl(mFimc, VIDIOC_REQBUFS, &rq) && rq.count >= 1;
    if (mUserPtr) {
        for (int k = 0; k < 3; k++) {
            mFimcLen[k] = (f.fmt.pix_mp.plane_fmt[k].sizeimage + 4095) & ~4095u;
            void *m = NULL;
            if (posix_memalign(&m, 4096, mFimcLen[k])) { mFimcMap[k] = NULL; return false; }
            memset(m, 0, mFimcLen[k]);
            mFimcMap[k] = (uint8_t *)m;
        }
        v4l2_buffer b; v4l2_plane p[VIDEO_MAX_PLANES];
        initBuf(&b, p, CAP_T, V4L2_MEMORY_USERPTR, 0, 3);
        fillCapPlanes(p);
        if (xioctl(mFimc, VIDIOC_QBUF, &b)) {
            ALOGW("FIMC USERPTR QBUF refused (%d), using MMAP", errno);
            for (int k = 0; k < 3; k++) { free(mFimcMap[k]); mFimcMap[k] = NULL; }
            mUserPtr = false;
        } else {
            // probe only: take it back so emitFrames can queue it per frame
            t = CAP_T;
            xioctl(mFimc, VIDIOC_STREAMOFF, &t);
        }
    }
    if (!mUserPtr) {
        memset(&rq, 0, sizeof(rq));
        rq.count = 0; rq.type = CAP_T; rq.memory = V4L2_MEMORY_USERPTR;
        xioctl(mFimc, VIDIOC_REQBUFS, &rq);
        memset(&rq, 0, sizeof(rq));
        rq.count = 1; rq.type = CAP_T; rq.memory = V4L2_MEMORY_MMAP;
        if (xioctl(mFimc, VIDIOC_REQBUFS, &rq) || rq.count < 1) { ALOGE("FIMC REQBUFS cap %d", errno); return false; }
        v4l2_buffer b; v4l2_plane p[VIDEO_MAX_PLANES];
        initBuf(&b, p, CAP_T, V4L2_MEMORY_MMAP, 0, 3);
        if (xioctl(mFimc, VIDIOC_QUERYBUF, &b)) return false;
        for (int k = 0; k < 3; k++) {
            mFimcLen[k] = p[k].length;
            mFimcMap[k] = (uint8_t *)mmap(NULL, p[k].length, PROT_READ, MAP_SHARED, mFimc,
                                          p[k].m.mem_offset);
            if (mFimcMap[k] == MAP_FAILED) { mFimcMap[k] = NULL; return false; }
        }
    }
    ALOGI("FIMC capture memory: %s", mUserPtr ? "USERPTR (cached)" : "MMAP (uncached)");
    t = OUT_T;
    if (xioctl(mFimc, VIDIOC_STREAMON, &t)) return false;
    t = CAP_T;
    if (xioctl(mFimc, VIDIOC_STREAMON, &t)) return false;
    mCapReady = true;
    mCapFailed = false;
    ALOGI("stream %ux%u (coded %ux%u), %u capture buffers", mW, mH, mCodedW, mCodedH, mCapCount);
    return true;
}

void SoftMfcH264::fillCapPlanes(v4l2_plane *p) {
    for (int k = 0; k < 3; k++) {
        p[k].m.userptr = (unsigned long)mFimcMap[k];
        p[k].length = mFimcLen[k];
    }
}

bool SoftMfcH264::queueInput(const uint8_t *data, size_t len, int64_t ts) {
    int slot = -1;
    for (int tries = 0; tries < 2 && slot < 0; tries++) {
        for (unsigned i = 0; i < kMfcOut; i++)
            if (!mInBusy[i]) { slot = i; break; }
        if (slot < 0 && !reclaimInput(500)) return false;
    }
    if (slot < 0) return false;
    size_t pre = mNeedCsd ? mCsd.size() : 0;
    if (pre + len > mInLen[slot]) { ALOGE("AU too large %zu", pre + len); return false; }
    if (pre) memcpy(mInMap[slot], mCsd.data(), pre);
    if (len) memcpy(mInMap[slot] + pre, data, len);
    mNeedCsd = false;
    v4l2_buffer b; v4l2_plane p[VIDEO_MAX_PLANES];
    initBuf(&b, p, OUT_T, V4L2_MEMORY_MMAP, slot, 1);
    p[0].bytesused = pre + len;
    b.timestamp.tv_sec = ts / 1000000;
    b.timestamp.tv_usec = ts % 1000000;
    if (xioctl(mMfc, VIDIOC_QBUF, &b)) { ALOGE("MFC QBUF out %d", errno); return false; }
    mInBusy[slot] = true;
    if (!mStreaming) {
        int t = OUT_T;
        if (xioctl(mMfc, VIDIOC_STREAMON, &t)) return false;
        mStreaming = true;
    }
    // MFC returns the bitstream buffer once the picture is decoded.
    return reclaimInput(500);
}

bool SoftMfcH264::reclaimInput(int timeoutMs) {
    bool got = false;
    for (;;) {
        v4l2_buffer b; v4l2_plane p[VIDEO_MAX_PLANES];
        initBuf(&b, p, OUT_T, V4L2_MEMORY_MMAP, 0, 1);
        if (!xioctl(mMfc, VIDIOC_DQBUF, &b)) {
            mInBusy[b.index] = false;
            got = true;
            continue;
        }
        if (errno != EAGAIN) return false;
        if (got || timeoutMs <= 0) return true;   // still busy is not fatal
        if (!mCapReady) {
            setupCapture();          // decoding stalls until capture buffers exist
            if (mCapFailed) return false;
        }
        pollfd w = { mMfc, POLLOUT, 0 };
        poll(&w, 1, 10);
        timeoutMs -= 10;
    }
}

void SoftMfcH264::collectFrames() {
    if (!mCapReady && !setupCapture()) return;
    for (;;) {
        v4l2_buffer b; v4l2_plane p[VIDEO_MAX_PLANES];
        initBuf(&b, p, CAP_T, V4L2_MEMORY_MMAP, 0, 2);
        if (xioctl(mMfc, VIDIOC_DQBUF, &b)) return;
        if (!p[0].bytesused) {      // end of stream; the buffer stays with us
            mSawLast = true;
            continue;
        }
        if (b.flags & V4L2_BUF_FLAG_LAST) mSawLast = true;
        if (b.flags & V4L2_BUF_FLAG_ERROR) {
            initBuf(&b, p, CAP_T, V4L2_MEMORY_MMAP, b.index, 2);
            xioctl(mMfc, VIDIOC_QBUF, &b);
            continue;
        }
        Ready r = { b.index, (int64_t)b.timestamp.tv_sec * 1000000 + b.timestamp.tv_usec };
        mReady.push_back(r);
    }
}

static int64_t nowUs() {
    timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec * 1000000 + t.tv_nsec / 1000;
}
static int64_t gFimcUs, gCopyUs, gFrames, gWinStart;

bool SoftMfcH264::emitFrames(bool *portWillReset) {
    List<BufferInfo *> &outQueue = getPortQueue(1);
    while (!mReady.empty() && !outQueue.empty()) {
        handlePortSettingsChange(portWillReset, mW, mH);
        if (*portWillReset) return true;
        Ready r = *mReady.begin();
        mReady.erase(mReady.begin());

        v4l2_buffer b; v4l2_plane p[VIDEO_MAX_PLANES];
        initBuf(&b, p, OUT_T, V4L2_MEMORY_DMABUF, r.idx, 2);
        for (int k = 0; k < 2; k++) {
            p[k].m.fd = mCapFd[r.idx][k];
            p[k].length = mCapLen[r.idx][k];
            p[k].bytesused = mCapLen[r.idx][k];
        }
        int64_t t0 = nowUs();
        bool ok = !xioctl(mFimc, VIDIOC_QBUF, &b);
        v4l2_buffer c; v4l2_plane cpl[VIDEO_MAX_PLANES];
        initBuf(&c, cpl, CAP_T, mUserPtr ? V4L2_MEMORY_USERPTR : V4L2_MEMORY_MMAP, 0, 3);
        if (mUserPtr) fillCapPlanes(cpl);
        ok = ok && !xioctl(mFimc, VIDIOC_QBUF, &c);
        pollfd w = { mFimc, POLLIN, 0 };
        ok = ok && poll(&w, 1, 500) > 0;
        initBuf(&c, cpl, CAP_T, mUserPtr ? V4L2_MEMORY_USERPTR : V4L2_MEMORY_MMAP, 0, 3);
        ok = ok && !xioctl(mFimc, VIDIOC_DQBUF, &c);
        initBuf(&b, p, OUT_T, V4L2_MEMORY_DMABUF, 0, 2);
        xioctl(mFimc, VIDIOC_DQBUF, &b);
        // give the picture back to the decoder
        initBuf(&b, p, CAP_T, V4L2_MEMORY_MMAP, r.idx, 2);
        xioctl(mMfc, VIDIOC_QBUF, &b);
        int64_t t1 = nowUs();
        if (!ok) { ALOGE("FIMC convert failed %d", errno); return false; }

        BufferInfo *outInfo = *outQueue.begin();
        OMX_BUFFERHEADERTYPE *outHeader = outInfo->mHeader;
        outHeader->nOffset = 0;
        outHeader->nFlags = 0;
        outHeader->nFilledLen = outputBufferWidth() * outputBufferHeight() * 3 / 2;
        outHeader->nTimeStamp = r.ts;
        if (outHeader->nAllocLen >= outHeader->nFilledLen) {
            copyYV12FrameToOutputBuffer(outHeader->pBuffer, mFimcMap[0], mFimcMap[1], mFimcMap[2],
                                        mFimcStride[0], mFimcStride[1], mFimcStride[2]);
        } else {
            outHeader->nFilledLen = 0;
        }
        int64_t t2 = nowUs();
        gFimcUs += t1 - t0; gCopyUs += t2 - t1; gFrames++;
        if (!gWinStart) gWinStart = t0;
        if (t2 - gWinStart >= 1000000) {
            ALOGI("perf: %lld frames/s, fimc %lld us/frame, copy %lld us/frame",
                  (long long)gFrames, (long long)(gFimcUs / gFrames), (long long)(gCopyUs / gFrames));
            gFimcUs = gCopyUs = gFrames = 0; gWinStart = t2;
        }
        outInfo->mOwnedByUs = false;
        outQueue.erase(outQueue.begin());
        notifyFillBufferDone(outHeader);
    }
    return true;
}

void SoftMfcH264::emitEos() {
    List<BufferInfo *> &outQueue = getPortQueue(1);
    if (outQueue.empty()) return;
    BufferInfo *outInfo = *outQueue.begin();
    outQueue.erase(outQueue.begin());
    OMX_BUFFERHEADERTYPE *outHeader = outInfo->mHeader;
    outHeader->nTimeStamp = 0;
    outHeader->nFilledLen = 0;
    outHeader->nFlags = OMX_BUFFERFLAG_EOS;
    outInfo->mOwnedByUs = false;
    notifyFillBufferDone(outHeader);
    mEos = EOS_DONE;
}

void SoftMfcH264::onQueueFilled(OMX_U32 /* portIndex */) {
    if (mFailed) {
        notify(OMX_EventError, OMX_ErrorUndefined, 0, NULL);
        mFailed = false;  // report once
        return;
    }
    if (mCapFailed) {
        notify(OMX_EventError, OMX_ErrorHardware, 0, NULL);
        mCapFailed = false;
        mFailed = false;
        return;
    }
    if (mOutputPortSettingsChange != NONE || mEos == EOS_DONE) return;

    List<BufferInfo *> &inQueue = getPortQueue(0);
    bool portWillReset = false;

    // frames decoded earlier first
    if (mStreaming) collectFrames();
    if (!emitFrames(&portWillReset)) { notify(OMX_EventError, OMX_ErrorUndefined, 0, NULL); return; }
    if (portWillReset) return;

    while (!inQueue.empty() && mEos == RUNNING && mReady.size() < 2) {
        BufferInfo *inInfo = *inQueue.begin();
        OMX_BUFFERHEADERTYPE *inHeader = inInfo->mHeader;
        const uint8_t *data = inHeader->pBuffer + inHeader->nOffset;
        size_t len = inHeader->nFilledLen;
        bool eos = inHeader->nFlags & OMX_BUFFERFLAG_EOS;

        if (inHeader->nFlags & OMX_BUFFERFLAG_CODECCONFIG) {
            mCsd.insert(mCsd.end(), data, data + len);
            mNeedCsd = true;
        } else if (len) {
            if (!queueInput(data, len, inHeader->nTimeStamp)) {
                notify(OMX_EventError, OMX_ErrorUndefined, 0, NULL);
                return;
            }
        }
        inQueue.erase(inQueue.begin());
        inInfo->mOwnedByUs = false;
        notifyEmptyBufferDone(inHeader);

        if (eos) {
            if (mStreaming) {
                queueInput(NULL, 0, 0);   // empty buffer: drain the decoder
                mEos = EOS_QUEUED;
            } else {
                mEos = EOS_QUEUED;
                mSawLast = true;
            }
        }
        if (mStreaming) collectFrames();
        if (!emitFrames(&portWillReset)) { notify(OMX_EventError, OMX_ErrorUndefined, 0, NULL); return; }
        if (portWillReset) return;
    }

    if (mEos == EOS_QUEUED) {
        for (int i = 0; i < 40 && !mSawLast; i++) {
            pollfd w = { mMfc, POLLIN, 0 };
            poll(&w, 1, 25);
            collectFrames();
            if (!emitFrames(&portWillReset)) return;
            if (portWillReset) return;
        }
        collectFrames();
        if (!emitFrames(&portWillReset) || portWillReset) return;
        if (mReady.empty()) emitEos();
    }
}

void SoftMfcH264::onPortFlushCompleted(OMX_U32 portIndex) {
    if (portIndex == kInputPortIndex) {
        // Seek: start a fresh decoder context; the stored SPS/PPS go in front
        // of the next access unit.
        closeDecoder();
        if (!openDecoder()) mFailed = true;
        mEos = RUNNING;
    }
}

void SoftMfcH264::onReset() {
    SoftVideoDecoderOMXComponent::onReset();
    closeDecoder();
    mCsd.clear();
    if (!openDecoder()) mFailed = true;
    mEos = RUNNING;
}

}  // namespace android

android::SoftOMXComponent *createSoftOMXComponent(
        const char *name, const OMX_CALLBACKTYPE *callbacks,
        OMX_PTR appData, OMX_COMPONENTTYPE **component) {
    int fd = android::findNode("s5p-mfc", "dec");
    if (fd < 0) return NULL;
    close(fd);
    return new android::SoftMfcH264(name, callbacks, appData, component);
}
