// SHA-256 volgens FIPS 180-4.
#include "som.h"

#include <algorithm>
#include <cstring>

namespace {
const uint32_t K[64] = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2};
uint32_t rol(uint32_t x, int n) { return (x >> n) | (x << (32 - n)); }
}  // namespace

void Som::blok(const uint8_t* p) {
	uint32_t w[64];
	for (int i = 0; i < 16; i++) w[i] = uint32_t(p[i * 4]) << 24 | uint32_t(p[i * 4 + 1]) << 16 | uint32_t(p[i * 4 + 2]) << 8 | p[i * 4 + 3];
	for (int i = 16; i < 64; i++) w[i] = w[i - 16] + w[i - 7] + (rol(w[i - 15], 7) ^ rol(w[i - 15], 18) ^ (w[i - 15] >> 3)) + (rol(w[i - 2], 17) ^ rol(w[i - 2], 19) ^ (w[i - 2] >> 10));
	uint32_t a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], q = h[7];
	for (int i = 0; i < 64; i++) {
		const uint32_t een = q + (rol(e, 6) ^ rol(e, 11) ^ rol(e, 25)) + ((e & f) ^ (~e & g)) + K[i] + w[i];
		const uint32_t twee = (rol(a, 2) ^ rol(a, 13) ^ rol(a, 22)) + ((a & b) ^ (a & c) ^ (b & c));
		q = g; g = f; f = e; e = d + een; d = c; c = b; b = a; a = een + twee;
	}
	h[0] += a; h[1] += b; h[2] += c; h[3] += d; h[4] += e; h[5] += f; h[6] += g; h[7] += q;
}

void Som::erbij(const void* gegevens, size_t maat) {
	const uint8_t* p = static_cast<const uint8_t*>(gegevens);
	totaal += maat;
	while (maat > 0) {
		if (vol == 0 && maat >= 64) {
			blok(p);
			p += 64;
			maat -= 64;
			continue;
		}
		const size_t n = std::min(maat, 64 - vol);
		memcpy(rest + vol, p, n);
		vol += n;
		p += n;
		maat -= n;
		if (vol == 64) {
			blok(rest);
			vol = 0;
		}
	}
}

std::string Som::klaar() {
	const uint64_t bits = totaal * 8;
	const uint8_t een = 0x80, nul = 0;
	erbij(&een, 1);
	while (vol != 56) erbij(&nul, 1);
	uint8_t lengte[8];
	for (int i = 0; i < 8; i++) lengte[i] = uint8_t(bits >> (56 - 8 * i));
	erbij(lengte, 8);
	std::string uit;
	for (uint32_t x : h) for (int i = 28; i >= 0; i -= 4) uit += "0123456789abcdef"[(x >> i) & 15];
	return uit;
}

std::string som_van(const void* gegevens, size_t maat) {
	Som s;
	s.erbij(gegevens, maat);
	return s.klaar();
}
