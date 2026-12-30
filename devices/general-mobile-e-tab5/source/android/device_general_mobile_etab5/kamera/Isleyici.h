/*
 * MT6592 ham Bayer karesini YUV'ye cevirir; otomatik pozlama, beyaz ayari ve odak.
 * SPDX-License-Identifier: Apache-2.0
 */
#pragma once

#include <cstddef>
#include <cstdint>
#include <condition_variable>
#include <functional>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace etab5 {

struct Kip {
    int w, h;
    uint32_t satir;     // en kucuk kare boyu
    int64_t satirNs;    // bir satirin suresi
    int fps;
};

struct Sensor {
    const char* ad;
    int giris;          // VIDIOC_S_INPUT
    uint32_t fourcc;
    bool rg;            // true: RG/GB, false: GR/BG
    int siyah;
    bool odakVar;
    float odakUzakligi, enF, enMm, boyMm;
    std::vector<Kip> kipler;
};

const Sensor& sensorBilgi(int kamera);

struct Bolge {
    float x0 = 0, y0 = 0, x1 = 0, y1 = 0;  // 0..1; x1 <= x0 ise yok
    bool var() const { return x1 > x0 && y1 > y0; }
};

struct Istek {
    bool aeAcik = true, aeKilit = false, awbKilit = false;
    int aeTelafi = 0;           // 1/3 durak
    int fpsEnAz = 10;
    int64_t elPoz = 0;          // aeAcik=false iken ns
    int elIso = 0;
    enum Af { KAPALI, OTO, SUREKLI } af = SUREKLI;
    enum Tetik { YOK, BASLA, IPTAL } tetik = YOK;
    Bolge aeBolge, afBolge;
};

struct Sonuc {
    int64_t pozNs = 0, kareNs = 0;
    int iso = 100;
    bool aeOturdu = false, aeKaranlik = false, awbOturdu = false;
    enum Af { BOSTA, TARIYOR, NETTI, KILIT_TARIYOR, KILITLI, KILITLI_BULANIK } af = BOSTA;
};

struct Yuv {
    uint8_t *y, *u, *v;
    size_t ys, cs;
};

class Havuz {
  public:
    explicit Havuz(int n);
    ~Havuz();
    // f(parca) 0..n-1 icin; hepsi bitince doner
    void calistir(int parca, const std::function<void(int)>& f);

  private:
    void dongu();
    std::mutex mK;
    std::condition_variable mVar, mBitti;
    std::vector<std::thread> mT;
    const std::function<void(int)>* mF = nullptr;
    int mSira = 0, mToplam = 0, mKalan = 0;
    bool mCik = false;
};

// Donanima yazma: test icin degistirilebilir
struct Denetim {
    std::function<void(int satir, int kazanc)> pozlama;
    std::function<void(int konum)> odak;
    std::function<int64_t()> saat;
};

class Isleyici {
  public:
    Isleyici(int kamera, Denetim d);

    // Akis baslamadan once: kipi secer, son bilinen pozlamayi yazar
    void baslat(int w, int h);
    // Yari boy: 2x2 blok tek piksel. ts: karenin bittigi an (monotonik ns)
    void isle(const uint8_t* ham, size_t adim, bool yari, const Yuv& cikis, const Istek& is,
              int64_t ts, Sonuc* sonuc);
    std::string durum();

    static constexpr int BX = 16, BY = 12;  // istatistik bolgeleri

  private:
    struct Ist {
        uint32_t r[BY][BX], g[BY][BX], b[BY][BX], n[BY][BX], doy[BY][BX];
        uint64_t net[BY][BX], kaba[BY][BX];  // ince ve genis olcekli fark kareleri
        uint32_t nk[BY][BX];
    };
    void bant(const uint8_t* ham, size_t adim, bool yari, const Yuv& o, int y0, int y1, Ist* s);
    void topla(const uint16_t* a, const uint16_t* b, int y, Ist* s) const;
    void ucA(const Ist& s, const Istek& is, int64_t ts);
    void pozlamaDongusu(const Ist& s, const Istek& is, int64_t ts);
    void beyazDongusu(const Ist& s, const Istek& is);
    void odakDongusu(const Ist& s, const Istek& is, int64_t ts);
    void pozAyarla(double e, const Istek& is);
    void pozYaz(int64_t ns, double kazanc);
    void odakYaz(int p);
    void taramaBasla(bool kilitli);
    void tabloKur();
    int netEn() const { return mKip.w > 2000 ? 8 : 4; }  // genis farkta toplanan yesil piksel
    double netlik(const Ist& s, const Istek& is) const;
    int64_t kareSuresi() const;

    const Sensor& mS;
    const int mKamera;
    Denetim mD;
    Havuz mHavuz;
    std::mutex mK;
    Kip mKip{};

    // pozlama
    int mSatir = 900, mKaz = 128;
    double mSay = 1.0;              // sayisal kazanc
    int64_t mPozZaman = 0;
    double mOlcum = 0;
    bool mAeOturdu = false, mAeKaranlik = false;
    // beyaz
    double mWr = 1.6, mWb = 1.6;
    int mAwbKare = 0;
    bool mAwbOturdu = false;
    // odak
    Sonuc::Af mAf = Sonuc::BOSTA;
    bool mTara = false, mTaraKilit = false, mInce = false, mIlkOdak = true;
    int mKonum = 150, mSonHedef = 0, mAdim = 0, mEnIyiKonum = 0, mTaraBas = 0, mTaraSon = 0;
    double mEnIyi = 0, mEnKotu = 0, mRefNet = 0, mRefOlcum = 0;
    int mBozuk = 0;
    int64_t mOdakZaman = 0;
    // renk
    int mM[9]{};
    uint8_t mGama[1024];
    // sure olcumu
    double mSureMs = 0;
    uint64_t mSayac = 0;
};

}  // namespace etab5
