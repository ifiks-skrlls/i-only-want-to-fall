"""Optional source generator for original periodic wind assets. Requires NumPy only to regenerate."""
from pathlib import Path
import numpy as np
import wave

root=Path(__file__).resolve().parents[1]/'audio'
root.mkdir(exist_ok=True)
rate=22050
seconds=12
n=rate*seconds
f=np.fft.rfftfreq(n,1/rate)
t=np.arange(n)/rate

def noise(seed,low,high,exponent):
    rng=np.random.default_rng(seed)
    spectrum=np.fft.rfft(rng.normal(size=n))
    # Smooth band limits, periodic modulation; no fade-out seam or pitch tone.
    band=(1-np.exp(-(f/low)**4))*np.exp(-(f/high)**2)/(1+f/low)**exponent
    signal=np.fft.irfft(spectrum*band,n=n)
    signal/=np.std(signal)
    return signal

for name,seed,lo,hi,ex in [('wind_body',172,48,690,.7),('wind_air',931,370,3900,.45)]:
    x=noise(seed,lo,hi,ex)
    modulation=1+.15*np.sin(2*np.pi*t*5/seconds)+.10*np.cos(2*np.pi*t*9/seconds+.6)+.06*np.sin(2*np.pi*t*17/seconds)
    x=np.tanh(x*modulation*.34)*.84
    pcm=np.round(x*32767).astype('<i2')
    with wave.open(str(root/(name+'.wav')),'wb') as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes(pcm.tobytes())
    print(name,'peak',round(float(np.max(np.abs(x))),3),'RMS',round(float(np.sqrt(np.mean(x*x))),3),'seam',abs(float(x[0]-x[-1])))
