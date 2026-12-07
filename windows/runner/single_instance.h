#ifndef RUNNER_SINGLE_INSTANCE_H_
#define RUNNER_SINGLE_INSTANCE_H_

namespace keykey {

// Tek örnek kilidini (main.cpp) bırakır: kurucu çalışmadan önce, kurucunun
// AppMutex denetimi KeyKey'i kapanmış görsün diye.
void ReleaseSingleInstance();

// Kurucu başlatılamadıysa kilidi yeniden alır.
void ReacquireSingleInstance();

}  // namespace keykey

#endif  // RUNNER_SINGLE_INSTANCE_H_
