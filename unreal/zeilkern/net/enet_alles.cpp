// Bouwt ENet (net/enet, niet zelf geschreven) als één bestand, zodat Unreal en de losse server er niets extra's voor hoeven te doen.
#if defined(_MSC_VER)
#pragma warning(disable : 4245 4456 4457 4458 4701 4703 4996 5054 5287)
#elif defined(__clang__)
#pragma clang diagnostic ignored "-Wdeprecated-enum-enum-conversion"
#pragma clang diagnostic ignored "-Wdeprecated-anon-enum-enum-conversion"
#else
#pragma GCC diagnostic ignored "-Wdeprecated-enum-enum-conversion"
#endif
#ifndef _WIN32
#define HAS_GETADDRINFO 1
#define HAS_GETNAMEINFO 1
#define HAS_INET_PTON 1
#define HAS_INET_NTOP 1
#define HAS_POLL 1
#define HAS_FCNTL 1
#define HAS_MSGHDR_FLAGS 1
#define HAS_SOCKLEN_T 1
#endif
#include "enet/callbacks.c"
#include "enet/compress.c"
#include "enet/host.c"
#include "enet/list.c"
#include "enet/packet.c"
#include "enet/peer.c"
#include "enet/protocol.c"
#include "enet/unix.c"
#include "enet/win32.c"
