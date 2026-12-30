/*
 * SPDX-License-Identifier: Apache-2.0
 *
 * Ham bicim: 4 piksel 5 bayt, kucuk uclu 10 bit (MT6592 ISP pass1, imgo).
 */
#include "Isleyici.h"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstring>
#if defined(__ARM_NEON)
#include <arm_neon.h>
#endif

namespace etab5 {

#define DORTLU(a, b, c, d) \
    ((uint32_t)(a) | (uint32_t)(b) << 8 | (uint32_t)(c) << 16 | (uint32_t)(d) << 24)

static constexpr int64_t MS = 1000000;
static constexpr double KAZ_ENCOK = 16.0;

const Sensor& sensorBilgi(int kamera) {
    // Arka satir suresi: 0xb5c piksel / 85,8 MHz. On: olculen kare hizindan yaklasik.
    static const Sensor s[2] = {
            {"S5K4E1GA", 0, DORTLU('M', 'B', 'g', 'A'), false, 64, true, 2.8f, 2.4f, 3.61f, 2.71f,
             {{1280, 960, 992, 33893, 30}, {2560, 1920, 1972, 33893, 15}}},
            {"GC2235", 1, DORTLU('M', 'B', 'R', 'A'), true, 0, false, 2.4f, 2.8f, 2.80f, 2.10f,
             {{1600, 1200, 1248, 40000, 20}}},
    };
    return s[kamera ? 1 : 0];
}

/* ---------------- is parcaciklari ---------------- */

Havuz::Havuz(int n) {
    for (int i = 0; i < n; i++) mT.emplace_back([this] { dongu(); });
}

Havuz::~Havuz() {
    {
        std::lock_guard<std::mutex> l(mK);
        mCik = true;
    }
    mVar.notify_all();
    for (auto& t : mT) t.join();
}

void Havuz::dongu() {
    std::unique_lock<std::mutex> l(mK);
    for (;;) {
        mVar.wait(l, [this] { return mCik || mSira < mToplam; });
        if (mCik) return;
        int i = mSira++;
        auto* f = mF;
        l.unlock();
        (*f)(i);
        l.lock();
        if (--mKalan == 0) mBitti.notify_all();
    }
}

void Havuz::calistir(int parca, const std::function<void(int)>& f) {
    std::unique_lock<std::mutex> l(mK);
    mF = &f;
    mSira = 0;
    mToplam = mKalan = parca;
    mVar.notify_all();
    while (mSira < mToplam) {  // cagiran da calisir
        int i = mSira++;
        l.unlock();
        f(i);
        l.lock();
        --mKalan;
    }
    mBitti.wait(l, [this] { return mKalan == 0; });
    mToplam = 0;
    mSira = 0;
}

/* ---------------- satir islemleri ---------------- */

// DMA bellegi onbelleksiz: once satiri buyuk parcalarla kopyala
static void satirKopyala(uint8_t* d, const uint8_t* s, size_t n) {
#if defined(__ARM_NEON)
    size_t i = 0;
    for (; i + 64 <= n; i += 64) {
        uint8x16_t a = vld1q_u8(s + i), b = vld1q_u8(s + i + 16);
        uint8x16_t c = vld1q_u8(s + i + 32), e = vld1q_u8(s + i + 48);
        vst1q_u8(d + i, a);
        vst1q_u8(d + i + 16, b);
        vst1q_u8(d + i + 32, c);
        vst1q_u8(d + i + 48, e);
    }
    if (i < n) memcpy(d + i, s + i, n - i);
#else
    memcpy(d, s, n);
#endif
}

// siyah duzeyi cikarilmis 10 bit deger; s, sonunda en az 16 bayt bosluk olan tampon
static void satirAc(const uint8_t* s, uint16_t* d, int w, int siyah) {
    int x = 0;
#if defined(__ARM_NEON)
    static const uint8_t t0[8] = {0, 1, 1, 2, 2, 3, 3, 4}, t1[8] = {5, 6, 6, 7, 7, 8, 8, 9};
    static const int16_t k[8] = {0, -2, -4, -6, 0, -2, -4, -6};
    const uint8x8_t i0 = vld1_u8(t0), i1 = vld1_u8(t1);
    const int16x8_t kay = vld1q_s16(k);
    const uint16x8_t mask = vdupq_n_u16(1023), sy = vdupq_n_u16(siyah);
    for (; x + 8 <= w; x += 8, s += 10) {
        uint8x8x2_t v = {{vld1_u8(s), vld1_u8(s + 8)}};
        uint16x8_t p = vreinterpretq_u16_u8(vcombine_u8(vtbl2_u8(v, i0), vtbl2_u8(v, i1)));
        p = vandq_u16(vshlq_u16(p, kay), mask);
        vst1q_u16(d + x, vqsubq_u16(p, sy));
    }
#endif
    for (; x < w; x += 4, s += 5) {
        int v[4] = {s[0] | (s[1] & 3) << 8, s[1] >> 2 | (s[2] & 15) << 6,
                    s[2] >> 4 | (s[3] & 63) << 4, s[3] >> 6 | s[4] << 2};
        for (int i = 0; i < 4; i++) d[x + i] = v[i] > siyah ? v[i] - siyah : 0;
    }
}

// rgb (dogrusal) -> matris -> gama -> 8 bit
static void renkSatir(const int16_t* __restrict r, const int16_t* __restrict g,
                      const int16_t* __restrict b, int n, const int* m, const uint8_t* gama,
                      uint8_t* __restrict R, uint8_t* __restrict G, uint8_t* __restrict B) {
    int16_t t[3][16];
    for (int x = 0; x < n; x += 16) {
        int k = std::min(16, n - x);
#if defined(__ARM_NEON)
        if (k == 16) {
            const int16x8_t tavan = vdupq_n_s16(1023), sifir = vdupq_n_s16(0);
            for (int i = 0; i < 16; i += 8) {
                int16x8_t vr = vld1q_s16(r + x + i), vg = vld1q_s16(g + x + i),
                          vb = vld1q_s16(b + x + i);
                for (int c = 0; c < 3; c++) {
                    const int* q = m + 3 * c;
                    int32x4_t lo = vmull_n_s16(vget_low_s16(vr), q[0]);
                    int32x4_t hi = vmull_n_s16(vget_high_s16(vr), q[0]);
                    lo = vmlal_n_s16(lo, vget_low_s16(vg), q[1]);
                    hi = vmlal_n_s16(hi, vget_high_s16(vg), q[1]);
                    lo = vmlal_n_s16(lo, vget_low_s16(vb), q[2]);
                    hi = vmlal_n_s16(hi, vget_high_s16(vb), q[2]);
                    int16x8_t o = vcombine_s16(vqshrn_n_s32(lo, 8), vqshrn_n_s32(hi, 8));
                    vst1q_s16(t[c] + i, vmaxq_s16(vminq_s16(o, tavan), sifir));
                }
            }
        } else
#endif
            for (int c = 0; c < 3; c++)
                for (int i = 0; i < k; i++) {
                    int v = (m[3 * c] * r[x + i] + m[3 * c + 1] * g[x + i] +
                             m[3 * c + 2] * b[x + i]) >> 8;
                    t[c][i] = std::clamp(v, 0, 1023);
                }
        for (int i = 0; i < k; i++) {
            R[x + i] = gama[t[0][i]];
            G[x + i] = gama[t[1][i]];
            B[x + i] = gama[t[2][i]];
        }
    }
}

static void ySatir(const uint8_t* __restrict R, const uint8_t* __restrict G,
                   const uint8_t* __restrict B, uint8_t* __restrict y, int n) {
    for (int x = 0; x < n; x++) y[x] = (77 * R[x] + 150 * G[x] + 29 * B[x] + 128) >> 8;
}

// iki satirdan 2x2 ortalamali renk farki (JFIF, tam aralik)
static void uvSatir(const uint8_t* const* a, const uint8_t* const* b, uint8_t* __restrict u,
                    uint8_t* __restrict v, int n) {
    const uint8_t *r0 = a[0], *g0 = a[1], *b0 = a[2], *r1 = b[0], *g1 = b[1], *b1 = b[2];
    for (int x = 0; x < n / 2; x++) {
        int r = r0[2 * x] + r0[2 * x + 1] + r1[2 * x] + r1[2 * x + 1];
        int g = g0[2 * x] + g0[2 * x + 1] + g1[2 * x] + g1[2 * x + 1];
        int bb = b0[2 * x] + b0[2 * x + 1] + b1[2 * x] + b1[2 * x + 1];
        u[x] = std::clamp(((-43 * r - 85 * g + 128 * bb + 512) >> 10) + 128, 0, 255);
        v[x] = std::clamp(((128 * r - 107 * g - 21 * bb + 512) >> 10) + 128, 0, 255);
    }
}

// Malvar-He-Cutler 5x5. q[0..4]: y-2..y+2 satirlari, soldan ve sagdan 2 piksel tasmali
static void renkCoz(const uint16_t* const* q, bool yesilBasta, bool kirmiziSatir, int n,
                    int16_t* __restrict r, int16_t* __restrict g, int16_t* __restrict b) {
    const uint16_t *__restrict m2 = q[0], *__restrict m1 = q[1], *__restrict s = q[2],
                   *__restrict p1 = q[3], *__restrict p2 = q[4];
    int16_t* __restrict kendi = kirmiziSatir ? r : b;  // bu satirdaki renk
    int16_t* __restrict obur = kirmiziSatir ? b : r;
    auto kis = [](int v) { return (int16_t)(v < 0 ? 0 : v > 1023 ? 1023 : v); };
    const int yes = yesilBasta ? 0 : 1, ren = 1 - yes;
    for (int x = yes; x < n; x += 2) {
        int c = s[x], yat = s[x - 1] + s[x + 1], dik = m1[x] + p1[x];
        int cap = m1[x - 1] + m1[x + 1] + p1[x - 1] + p1[x + 1];
        int y2 = s[x - 2] + s[x + 2], d2 = m2[x] + p2[x];
        g[x] = c;
        kendi[x] = kis((10 * c + 8 * yat - 2 * cap - 2 * y2 + d2 + 8) >> 4);
        obur[x] = kis((10 * c + 8 * dik - 2 * cap - 2 * d2 + y2 + 8) >> 4);
    }
    for (int x = ren; x < n; x += 2) {
        int c = s[x], yat = s[x - 1] + s[x + 1], dik = m1[x] + p1[x];
        int cap = m1[x - 1] + m1[x + 1] + p1[x - 1] + p1[x + 1];
        int u2 = s[x - 2] + s[x + 2] + m2[x] + p2[x];
        kendi[x] = c;
        g[x] = kis((4 * c + 2 * (yat + dik) - u2 + 4) >> 3);
        obur[x] = kis((12 * c + 4 * cap - 3 * u2 + 8) >> 4);
    }
}

/* ---------------- kare ---------------- */

Isleyici::Isleyici(int kamera, Denetim d)
    : mS(sensorBilgi(kamera)), mKamera(kamera), mD(std::move(d)), mHavuz(3) {
    tabloKur();
}

// 4 satirda bir dortlu satir, dortlulerin yarisi
void Isleyici::topla(const uint16_t* a, const uint16_t* b, int y, Ist* s) const {
    const int by = std::min(BY - 1, y * BY / mKip.h), blok = mKip.w / BX;
    const uint16_t *kr = mS.rg ? a : a + 1, *yg = mS.rg ? a + 1 : a, *mv = mS.rg ? b + 1 : b;
    const int doyum = (1023 - mS.siyah) * 96 / 100;
    for (int bx = 0; bx < BX; bx++) {
        uint32_t R = 0, G = 0, B = 0, n = 0, d = 0;
        uint64_t net = 0;
        const int son = std::min((bx + 1) * blok, mKip.w - 4);
        for (int x = bx * blok; x < son; x += 4) {
            int r = kr[x], g = yg[x], m = mv[x];
            if (x >= 4) {
                int f = 2 * g - yg[x - 2] - yg[x + 2];
                net += (uint64_t)(f * f);
            }
            if (g >= doyum || r >= doyum || m >= doyum) d++;
            R += r, G += g, B += m, n++;
        }
        const int m = netEn();
        for (int x = bx * blok; x + 4 * m <= son; x += 4 * m) {
            int f = 0;
            for (int j = 0; j < m; j++) f += yg[x + 2 * j] - yg[x + 2 * (m + j)];
            s->kaba[by][bx] += (uint64_t)((int64_t)f * f), s->nk[by][bx]++;
        }
        s->r[by][bx] += R, s->g[by][bx] += G, s->b[by][bx] += B;
        s->n[by][bx] += n, s->doy[by][bx] += d, s->net[by][bx] += net;
    }
}

void Isleyici::bant(const uint8_t* ham, size_t adim, bool yari, const Yuv& o, int y0, int y1,
                    Ist* s) {
    const int w = mKip.w, h = mKip.h, cw = yari ? w / 2 : w;
    constexpr int KEN = 8;
    std::vector<uint8_t> hs(adim + 32);
    std::vector<uint16_t> acik[6];
    for (auto& v : acik) v.resize(w + 2 * KEN);
    std::vector<int16_t> rgb[3];
    for (auto& v : rgb) v.resize(cw);
    std::vector<uint8_t> k8[2][3];
    for (auto& i : k8)
        for (auto& v : i) v.resize(cw);
    const uint8_t* p8[2][3];
    for (int i = 0; i < 2; i++)
        for (int c = 0; c < 3; c++) p8[i][c] = k8[i][c].data();

    auto oku = [&](int y, uint16_t* d) {
        satirKopyala(hs.data(), ham + (size_t)y * adim, adim);
        satirAc(hs.data(), d, w, mS.siyah);
    };
    auto yaz = [&](int cy) {  // rgb -> cikis satiri cy
        int i = cy & 1;
        renkSatir(rgb[0].data(), rgb[1].data(), rgb[2].data(), cw, mM, mGama, k8[i][0].data(),
                  k8[i][1].data(), k8[i][2].data());
        ySatir(p8[i][0], p8[i][1], p8[i][2], o.y + cy * o.ys, cw);
        if (i) uvSatir(p8[0], p8[1], o.u + cy / 2 * o.cs, o.v + cy / 2 * o.cs, cw);
    };

    if (yari) {
        uint16_t *a = acik[0].data(), *b = acik[1].data();
        for (int y = y0; y < y1; y += 2) {
            oku(y, a);
            oku(y + 1, b);
            if ((y & 7) == 0) topla(a, b, y, s);
            int16_t *r = rgb[0].data(), *g = rgb[1].data(), *m = rgb[2].data();
            if (mS.rg)
                for (int x = 0; x < cw; x++) {
                    r[x] = a[2 * x], m[x] = b[2 * x + 1];
                    g[x] = (a[2 * x + 1] + b[2 * x] + 1) >> 1;
                }
            else
                for (int x = 0; x < cw; x++) {
                    r[x] = a[2 * x + 1], m[x] = b[2 * x];
                    g[x] = (a[2 * x] + b[2 * x + 1] + 1) >> 1;
                }
            yaz(y / 2);
        }
        return;
    }

    // halka: satir y -> acik[(y + 6) % 6]
    auto yer = [&](int y) { return acik[(y + 6) % 6].data() + KEN; };
    auto getir = [&](int y) {
        int k = y < 0 ? -y : y >= h ? 2 * (h - 1) - y : y;  // renk duzenini koruyan ayna
        uint16_t* d = yer(y);
        oku(k, d);
        for (int i = 1; i <= 2; i++) d[-i] = d[i], d[w - 1 + i] = d[w - 1 - i];
    };
    for (int y = y0 - 2; y < y0 + 2; y++) getir(y);
    for (int y = y0; y < y1; y++) {
        getir(y + 2);
        const uint16_t* q[5];
        for (int i = 0; i < 5; i++) q[i] = yer(y - 2 + i);
        const bool cift = !(y & 1);
        if ((y & 7) == 0) topla(q[2], q[3], y, s);
        // GR: cift satir G R, tek satir B G; RG: cift satir R G, tek satir G B
        renkCoz(q, mS.rg ? !cift : cift, cift, w, rgb[0].data(), rgb[1].data(), rgb[2].data());
        yaz(y);
    }
}

void Isleyici::baslat(int w, int h) {
    std::lock_guard<std::mutex> l(mK);
    for (auto& k : mS.kipler)
        if (k.w == w && k.h == h) mKip = k;
    mD.pozlama(mSatir, mKaz);
    if (mS.odakVar) odakYaz(mKonum);
    mPozZaman = mD.saat();
}

int64_t Isleyici::kareSuresi() const {
    return std::max<int64_t>(mKip.satir, mSatir + 8) * mKip.satirNs;
}

void Isleyici::isle(const uint8_t* ham, size_t adim, bool yari, const Yuv& cikis, const Istek& is,
                    int64_t ts, Sonuc* sonuc) {
    std::lock_guard<std::mutex> l(mK);
    if (!mKip.w) return;
    auto t0 = std::chrono::steady_clock::now();
    constexpr int PARCA = 12;
    std::vector<Ist> ist(PARCA);
    memset(ist.data(), 0, sizeof(Ist) * PARCA);
    std::function<void(int)> f = [&](int i) {
        int a = mKip.h * i / PARCA & ~3, b = i == PARCA - 1 ? mKip.h : mKip.h * (i + 1) / PARCA & ~3;
        bant(ham, adim, yari, cikis, a, b, &ist[i]);
    };
    mHavuz.calistir(PARCA, f);
    Ist& s = ist[0];
    for (int i = 1; i < PARCA; i++)
        for (int y = 0; y < BY; y++)
            for (int x = 0; x < BX; x++) {
                s.r[y][x] += ist[i].r[y][x], s.g[y][x] += ist[i].g[y][x];
                s.b[y][x] += ist[i].b[y][x], s.n[y][x] += ist[i].n[y][x];
                s.doy[y][x] += ist[i].doy[y][x], s.net[y][x] += ist[i].net[y][x];
                s.kaba[y][x] += ist[i].kaba[y][x], s.nk[y][x] += ist[i].nk[y][x];
            }
    if (sonuc) {  // bu karenin degerleri: denetim donguleri degistirmeden once
        sonuc->pozNs = mSatir * mKip.satirNs;
        sonuc->iso = (int)(100 * mKaz / 64 * mSay);
    }
    ucA(s, is, ts);
    if (sonuc) {
        sonuc->kareNs = kareSuresi();
        sonuc->aeOturdu = mAeOturdu, sonuc->aeKaranlik = mAeKaranlik;
        sonuc->awbOturdu = mAwbOturdu, sonuc->af = mAf;
    }
    double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
    mSureMs = mSayac++ ? mSureMs * .9 + ms * .1 : ms;
}

/* ---------------- 3A ---------------- */

void Isleyici::ucA(const Ist& s, const Istek& is, int64_t ts) {
    pozlamaDongusu(s, is, ts);
    beyazDongusu(s, is);
    if (mS.odakVar) odakDongusu(s, is, ts);
    tabloKur();
}

static double bolgeAgirligi(const Bolge& b, int x, int y, double ic, double dis) {
    double cx = (x + .5) / Isleyici::BX, cy = (y + .5) / Isleyici::BY;
    return cx >= b.x0 && cx <= b.x1 && cy >= b.y0 && cy <= b.y1 ? ic : dis;
}

void Isleyici::pozYaz(int64_t ns, double kazanc) {
    int satir = std::clamp<int64_t>(ns / mKip.satirNs, 3, 8000);
    double k = std::max(1.0, kazanc * ns / (double)(satir * mKip.satirNs));
    int kaz = std::clamp((int)std::lround(std::min(k, KAZ_ENCOK) * 64), 64, 1024);
    mSay = std::clamp(k * 64 / kaz, 1.0, 2.5);
    if (satir == mSatir && kaz == mKaz) return;
    mSatir = satir, mKaz = kaz;
    mD.pozlama(satir, kaz);
    mPozZaman = mD.saat();
}

// e: ns x kazanc. 50 Hz isikta titreme olmasin diye sure 10 ms'nin kati
void Isleyici::pozAyarla(double e, const Istek& is) {
    static const struct { int ms; double kaz; } B[] = {{10, 2}, {20, 1.5}, {30, 4}, {60, 8}, {100, KAZ_ENCOK}};
    const int64_t encok = std::max<int64_t>(10 * MS, 1000 * MS / std::max(1, is.fpsEnAz));
    if (e < 10.0 * MS) return pozYaz((int64_t)e, 1);
    int64_t t = 10 * MS;
    for (auto& b : B) {
        if (b.ms * MS > encok) break;
        t = b.ms * MS;
        if (e <= t * b.kaz) break;
    }
    pozYaz(t, e / t);
}

void Isleyici::pozlamaDongusu(const Ist& s, const Istek& is, int64_t ts) {
    double top = 0, ag = 0, doy = 0, say = 0;
    const double tam = 1023 - mS.siyah;
    for (int y = 0; y < BY; y++)
        for (int x = 0; x < BX; x++) {
            if (!s.n[y][x]) continue;
            double n = s.n[y][x];
            double l = (.3 * s.r[y][x] * mWr + .59 * s.g[y][x] + .11 * s.b[y][x] * mWb) / n / tam;
            double dx = (x + .5) / BX - .5, dy = (y + .5) / BY - .5;
            double w = is.aeBolge.var() ? bolgeAgirligi(is.aeBolge, x, y, 8, .3)
                                        : 1.5 - 1.6 * std::sqrt(dx * dx + dy * dy);
            w = std::max(w, .2);
            top += w * std::min(l, 1.0), ag += w;
            doy += s.doy[y][x], say += n;
        }
    if (!ag) return;
    mOlcum = top / ag;
    if (!is.aeAcik) {
        mAeOturdu = true, mAeKaranlik = false;
        if (is.elPoz > 0) pozYaz(is.elPoz, std::max(1.0, is.elIso / 100.0));
        return;
    }
    if (is.aeKilit || mTara) return;  // odak taranirken isik sabit kalsin
    if (ts <= mPozZaman + 3 * kareSuresi()) return;

    double hedef = .15 * std::pow(2.0, is.aeTelafi / 3.0);
    double olcum = std::max(mOlcum, .0005);
    double oran = hedef / (olcum * mSay);
    if (doy > say * .08 && !is.aeBolge.var())  // parlak alan cok: biraz kis
        oran *= std::max(.65, 1 - (doy / say - .08) * 1.5);
    oran = std::clamp(oran, .15, 6.0);
    const double simdi = mSatir * mKip.satirNs * (mKaz / 64.0) * mSay;
    const double tavan = std::min<int64_t>(100 * MS, 1000 * MS / std::max(1, is.fpsEnAz)) * KAZ_ENCOK * 2.5;
    // olcum mSay'i icermez; hedefe giden toplam pozlama:
    const double yeni = std::min(simdi * oran, tavan);
    const double fark = yeni / simdi;
    mAeOturdu = fark > .88 && fark < 1.14;
    mAeKaranlik = yeni >= tavan * .99;
    if (!mAeOturdu) pozAyarla(fark > .5 && fark < 2 ? simdi * std::pow(fark, .8) : yeni, is);
}

void Isleyici::beyazDongusu(const Ist& s, const Istek& is) {
    if (is.awbKilit) return;
    double tr = 0, tb = 0, ag = 0;
    const double tam = 1023 - mS.siyah;
    for (int y = 0; y < BY; y++)
        for (int x = 0; x < BX; x++) {
            double n = s.n[y][x];
            if (!n || s.doy[y][x] > n * .05) continue;
            double r = s.r[y][x] / n, g = s.g[y][x] / n, b = s.b[y][x] / n;
            if (g < tam * .012 || g > tam * .85 || r < 2 || b < 2) continue;
            double lr = std::log(g / r), lb = std::log(g / b);
            // notr sayilabilecek aralik: kazanc 0,9..3,3
            if (lr < -.1 || lr > 1.2 || lb < -.1 || lb > 1.2) continue;
            // simdiki notr noktaya yakin bolgeler daha agir
            double ur = lr - std::log(mWr), ub = lb - std::log(mWb);
            double w = 1.0 / (1.0 + 4 * (ur * ur + ub * ub));
            tr += w * lr, tb += w * lb, ag += w;
        }
    if (ag < BX * BY * .06) return;  // yeterli bilgi yok: eskisi kalsin
    double hr = std::clamp(std::exp(tr / ag), 1.0, 3.2), hb = std::clamp(std::exp(tb / ag), 1.0, 3.2);
    double hiz = mAwbKare < 6 ? .5 : .08;
    mAwbKare++;
    mWr += (hr - mWr) * hiz, mWb += (hb - mWb) * hiz;
    mAwbOturdu = std::fabs(hr / mWr - 1) < .06 && std::fabs(hb / mWb - 1) < .06;
}

// Genis olcekli karsitlik, kum payi cikarilmis. Kumun ince farktaki payi 6 s^2, genis farkta 2 s^2 / m;
// los isikta ince fark tek basina kumu olcer ve bulanik kareyi de "net" gosterir.
double Isleyici::netlik(const Ist& s, const Istek& is) const {
    double net = 0, kaba = 0, nk = 0, par = 0, n = 0;
    Bolge orta;
    orta.x0 = orta.y0 = .3f, orta.x1 = orta.y1 = .7f;
    const Bolge& b = is.afBolge.var() ? is.afBolge : orta;
    for (int y = 0; y < BY; y++)
        for (int x = 0; x < BX; x++) {
            double w = bolgeAgirligi(b, x, y, 1, 0);
            net += w * s.net[y][x], par += w * s.g[y][x], n += w * s.n[y][x];
            kaba += w * s.kaba[y][x], nk += w * s.nk[y][x];
        }
    if (!n) {  // cok kucuk bolge: en yakin hucre
        int x = std::clamp((int)((b.x0 + b.x1) / 2 * BX), 0, BX - 1);
        int y = std::clamp((int)((b.y0 + b.y1) / 2 * BY), 0, BY - 1);
        net = s.net[y][x], par = s.g[y][x], n = s.n[y][x];
        kaba = s.kaba[y][x], nk = s.nk[y][x];
    }
    if (!n || !nk) return 0;
    par /= n;
    const double m = netEn();
    return std::max(0.0, kaba / nk / (m * m) - net / n / (3 * m)) / (par * par + 25);
}

void Isleyici::odakYaz(int p) {
    mKonum = p;
    mD.odak(p);
    mOdakZaman = mD.saat();
}

static constexpr int KABA = 100, INCE = 30, ODAK_SON = 900;
static constexpr int ODAK_VARSAYILAN = 100;    // yaklasik 2 m: belirgin tepe yoksa
static constexpr double NET_TABAN = .003;     // bunun altindaki netlik kumdan ayirt edilemez

void Isleyici::taramaBasla(bool kilitli) {
    mTara = true, mTaraKilit = kilitli, mInce = false;
    mAdim = KABA, mTaraBas = 0, mTaraSon = ODAK_SON;
    mEnIyi = 0, mEnKotu = 1e300, mEnIyiKonum = mKonum;
    mAf = kilitli ? Sonuc::KILIT_TARIYOR : Sonuc::TARIYOR;
    odakYaz(0);
}

void Isleyici::odakDongusu(const Ist& s, const Istek& is, int64_t ts) {
    if (is.af == Istek::KAPALI) {
        mTara = false, mAf = Sonuc::BOSTA;
        return;
    }
    if (is.tetik == Istek::IPTAL) {
        if (mTara && mTaraKilit) mTara = false, odakYaz(mEnIyiKonum);
        mAf = is.af == Istek::SUREKLI && !mIlkOdak ? Sonuc::NETTI : Sonuc::BOSTA;
        mRefNet = 0;
    } else if (is.tetik == Istek::BASLA) {
        if (is.af == Istek::SUREKLI && !is.afBolge.var() && (mTara || mAf == Sonuc::NETTI)) {
            if (mTara) mTaraKilit = true, mAf = Sonuc::KILIT_TARIYOR;
            else mAf = Sonuc::KILITLI;
        } else {
            taramaBasla(true);
        }
        return;
    }
    // lens yerine oturduktan sonra pozlanan ilk kareyi bekle
    if (ts <= mOdakZaman + 15 * MS + kareSuresi() + mSatir * mKip.satirNs) return;
    const double net = netlik(s, is);

    if (mTara) {
        if (net > mEnIyi) mEnIyi = net, mEnIyiKonum = mKonum;
        mEnKotu = std::min(mEnKotu, net);
        const bool gecti = mEnIyi > 2 * NET_TABAN && net < mEnIyi * .6 && mKonum >= mEnIyiKonum + 2 * mAdim;
        if (mKonum + mAdim <= mTaraSon && !gecti) return odakYaz(mKonum + mAdim);
        if (!mInce) {
            mInce = true, mAdim = INCE;
            mTaraBas = std::max(0, mEnIyiKonum - 2 * INCE);
            mTaraSon = std::min(1023, mEnIyiKonum + 2 * INCE);
            mEnIyi = 0;
            return odakYaz(mTaraBas);
        }
        const bool iyi = mEnIyi > NET_TABAN && mEnIyi > mEnKotu * 1.15;
        if (!iyi) mEnIyiKonum = ODAK_VARSAYILAN;
        mTara = false, mIlkOdak = false, mRefNet = 0, mBozuk = 0;
        mAf = mTaraKilit ? (iyi ? Sonuc::KILITLI : Sonuc::KILITLI_BULANIK) : Sonuc::NETTI;
        return odakYaz(mEnIyiKonum);
    }
    if (is.af != Istek::SUREKLI || mAf == Sonuc::KILITLI || mAf == Sonuc::KILITLI_BULANIK) return;
    if (!mAeOturdu && !mAeKaranlik) return;
    if (mIlkOdak) return taramaBasla(false);
    if (mRefNet <= 0) {
        mRefNet = net + NET_TABAN, mRefOlcum = mOlcum;
        return;
    }
    // sahne kalici degistiyse yeniden tara
    const double o = (net + NET_TABAN) / mRefNet, p = mOlcum / std::max(mRefOlcum, 1e-6);
    mBozuk = o < .5 || o > 2.2 || p < .55 || p > 1.8 ? mBozuk + 1 : 0;
    if (mBozuk >= 10) taramaBasla(false);
}

void Isleyici::tabloKur() {
    if (mSayac == 0)
        for (int i = 0; i < 1024; i++) {
            double x = i / 1023.0;
            double v = x <= .0031308 ? 12.92 * x : 1.055 * std::pow(x, 1 / 2.4) - .055;
            v += .10 * (v - .5) * 4 * v * (1 - v);  // hafif karsitlik
            mGama[i] = (uint8_t)std::clamp((int)std::lround(v * 255), 0, 255);
        }
    // yuksek kazancta renk gurultusu artar: doygunlugu azalt
    double doy = 1.45 - .45 * std::clamp((mKaz / 64.0 * mSay - 4) / 14, 0.0, 1.0);
    static const double L[3] = {.299, .587, .114};
    const double k[3] = {mWr, 1.0, mWb}, olcek = 1023.0 / (1023 - mS.siyah) * mSay * 256;
    for (int c = 0; c < 3; c++)
        for (int j = 0; j < 3; j++)
            mM[3 * c + j] = (int)std::lround((L[j] * (1 - doy) + (c == j ? doy : 0)) * k[j] * olcek);
}

std::string Isleyici::durum() {
    std::lock_guard<std::mutex> l(mK);
    char b[320];
    snprintf(b, sizeof(b),
             "%s %dx%d kare %llu isleme %.1f ms | satir %d kazanc %.2fx sayisal %.2f olcum %.3f%s | "
             "beyaz R %.2f B %.2f%s | odak %d durum %d",
             mS.ad, mKip.w, mKip.h, (unsigned long long)mSayac, mSureMs, mSatir, mKaz / 64.0, mSay,
             mOlcum, mAeOturdu ? " oturdu" : "", mWr, mWb, mAwbOturdu ? " oturdu" : "", mKonum, (int)mAf);
    return b;
}

}  // namespace etab5
