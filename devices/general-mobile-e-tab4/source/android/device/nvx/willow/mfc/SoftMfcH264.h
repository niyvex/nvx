/*
 * H.264 decoder on the Exynos4 MFC v5 (V4L2 stateful decoder), with the
 * tiled NV12MT output converted to planar I420 by the FIMC m2m.
 * SPDX-License-Identifier: Apache-2.0
 */
#ifndef SOFT_MFC_H264_H_
#define SOFT_MFC_H264_H_

#include <media/stagefright/omx/SoftVideoDecoderOMXComponent.h>
#include <utils/List.h>
#include <vector>
struct v4l2_plane;

namespace android {

struct SoftMfcH264 : public SoftVideoDecoderOMXComponent {
    SoftMfcH264(const char *name, const OMX_CALLBACKTYPE *callbacks,
                OMX_PTR appData, OMX_COMPONENTTYPE **component);

protected:
    virtual ~SoftMfcH264();
    virtual void onQueueFilled(OMX_U32 portIndex);
    virtual void onPortFlushCompleted(OMX_U32 portIndex);
    virtual void onReset();

private:
    enum { kNumInput = 8, kNumOutput = 8, kMfcOut = 4, kMaxCap = 24 };
    enum { RUNNING, EOS_QUEUED, EOS_DONE } mEos;

    int mMfc, mFimc;
    bool mStreaming;      // MFC output queue on
    bool mCapReady;       // capture + FIMC set up
    bool mFailed;
    uint8_t *mInMap[kMfcOut];
    size_t mInLen[kMfcOut];
    bool mInBusy[kMfcOut];
    unsigned mCapCount;
    int mCapFd[kMaxCap][2];
    unsigned mCapLen[kMaxCap][2];
    uint8_t *mFimcMap[3];
    size_t mFimcLen[3];
    unsigned mFimcStride[3];
    uint32_t mW, mH, mCodedW, mCodedH;
    std::vector<uint8_t> mCsd;
    bool mNeedCsd;
    struct Ready { unsigned idx; int64_t ts; };
    List<Ready> mReady;
    bool mSawLast;
    bool mCapFailed;
    bool mUserPtr;        // FIMC writes into our own cached memory
    void fillCapPlanes(v4l2_plane *p);

    bool openDecoder();
    void closeDecoder();
    bool setupCapture();
    bool queueInput(const uint8_t *data, size_t len, int64_t ts);
    bool reclaimInput(int timeoutMs);
    void collectFrames();
    bool emitFrames(bool *portWillReset);
    void emitEos();

    DISALLOW_EVIL_CONSTRUCTORS(SoftMfcH264);
};

}  // namespace android

#endif
