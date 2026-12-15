"""Render original 64-bar lounge/arcade arrangements as stereo Vorbis.
Requires numpy and soundfile. Run from repository root.
Each arrangement develops over eight sections instead of repeating a tiny phrase.
"""
from pathlib import Path
import numpy as np
import soundfile as sf

SR = 22050
OUT = Path('assets/music')
OUT.mkdir(exist_ok=True)
STATES = {'menu': (88, 50, 0.30), 'floor': (100, 50, .64), 'boss': (116, 45, .90), 'tension': (108, 48, .76)}
MOTIFS = [[0,2,4,6,4,2,1,2], [4,6,7,9,7,4,2,1], [2,4,6,4,1,2,0,-1], [7,6,4,2,4,1,2,0]]
PROGRESSION = [(0,[0,3,7,10,14]), (5,[0,3,7,10,14]), (3,[0,4,7,11,14]), (7,[0,4,7,10,14]),
               (0,[0,3,7,10,14]), (8,[0,4,7,11,14]), (5,[0,3,7,10,14]), (7,[0,4,7,10,13])]

def render(state, variant):
    bpm, tonic, energy = STATES[state]
    if variant == 'lofi': bpm *= .88
    if variant == 'arcade': bpm *= 1.08
    beat = 60/bpm
    duration = 64*4*beat
    samples = int(duration*SR)
    mix = np.zeros((samples,2),np.float32)
    rng = np.random.default_rng(sum(map(ord,state+variant)))

    def put(signal, start, gain=1, pan=0):
        start = int(start*SR)
        gains=np.array([np.sqrt((1-pan)/2),np.sqrt((1+pan)/2)],np.float32)*gain
        stereo=signal[:,None]*gains
        n=len(signal)
        # Wrap reverb/note tails at the loop seam.
        indices=(np.arange(n)+start)%samples
        mix[indices] += stereo

    def note(midi, start, length, gain, voice='keys', pan=0):
        t=np.arange(int((length+.22)*SR),dtype=np.float32)/SR
        f=440*2**((midi-69)/12)
        phase=2*np.pi*f*t
        if voice=='bass':
            sig=(np.sin(phase)+.12*np.sin(phase*2))*np.exp(-t*3)*np.minimum(t/.012,1)
        elif voice=='pad':
            sig=(np.sin(phase)+.14*np.sin(phase*2.002)+.07*np.sin(phase*3))*np.minimum(t/.15,1)*np.exp(-t/(length*.7))
        else:
            # Warm struck-string timbre, softened harmonics, no harsh square waves.
            sig=(np.sin(phase+.24*np.sin(phase*2)*np.exp(-t*7))+.22*np.sin(phase*2)*np.exp(-t*5)+.07*np.sin(phase*3)*np.exp(-t*9))
            sig*=np.minimum(t/.004,1)*np.exp(-t/(.30 if voice=='pluck' else .65))
            if variant=='arcade': sig+=.055*np.sin(phase*4)*np.exp(-t*10)
        sig*=np.clip((length+.22-t)/.22,0,1)
        put(sig,start,gain,pan)
        if voice not in ('bass','pad'):
            put(sig,start+beat*.75,gain*.16,-pan*.7)
            put(sig,start+beat*1.5,gain*.07,pan*.5)

    for bar in range(64):
        section=bar//8
        # Intro / theme / answer / stripped bridge / second theme / solo / peak / return.
        density=[.42,.72,.84,.38,.76,.92,1,.50][section]
        chord_index=(bar%8 + (2 if section==3 else 0))%8
        offset,chord=PROGRESSION[chord_index]
        root=tonic+offset
        at=bar*4*beat
        # Harmonic rhythm: short offbeat chords with a sustained, quiet upper extension.
        for hit in [0,.75,2.5]:
            if hit>0 and section in (0,3,7): continue
            for i,interval in enumerate(chord[1:]):
                note(root+12+interval,at+hit*beat+i*.012,beat*1.1,.035*density,'keys',(i-1.5)*.24)
        for i,interval in enumerate(chord[2:]):
            note(root+12+interval,at,beat*3.7,.014,'pad',(i-1)*.4)
        # Walking bass, with approach notes leading into the next harmony.
        bass_times=[0,1.5,2,3.5] if section not in (0,3) else [0,2.5]
        for j,pos in enumerate(bass_times):
            pitch=root-12+[0,7,12,7][j]
            if j==3 and bar%2: pitch=tonic+PROGRESSION[(chord_index+1)%8][0]-13
            note(pitch,at+pos*beat,beat*.68,.115*density,'bass',-.08)
        # Phrases breathe at bar boundaries; each section answers the previous one.
        motif=MOTIFS[(bar//2+section)%len(MOTIFS)]
        scale=[0,2,3,5,7,9,10]
        for step,pos in enumerate([0,.75,1.5,2,2.75,3.5]):
            if (bar%4==3 and step>3) or rng.random()>.40+density*.45: continue
            degree=motif[(step+bar%2*2)%8]
            octv,idx=divmod(degree,7)
            pitch=tonic+24+scale[idx]+12*octv
            if section==5: pitch+=12 if step%3==0 else 0
            # Downbeats land on chord tones, giving the melody harmonic direction.
            if step==0: pitch=root+24+chord[(bar//2)%3]
            note(pitch,at+pos*beat+rng.uniform(-.009,.009),beat*(.48 if step%2 else .8),.065*density,'pluck' if variant=='lofi' else 'keys',.18)
        drum_gain=energy*density*(.65 if variant=='lofi' else 1)
        if section==0 and bar<4: drum_gain*=.2
        for b in range(8):
            start=at+(b*.5+(0.055 if b%2 else 0))*beat
            t=np.arange(int(.065*SR))/SR
            hiss=rng.normal(0,1,len(t)).astype(np.float32)
            hiss=np.concatenate(([0],np.diff(hiss)))
            put(hiss*np.exp(-t*65),start,.010*drum_gain*(.6 if b%2 else 1),.3)
        for pos in [0,2.5]:
            t=np.arange(int(.24*SR))/SR
            kick=np.sin(2*np.pi*(48*t+5*(1-np.exp(-t*30))))*np.exp(-t*23)
            put(kick,at+pos*beat,.105*drum_gain)
        for pos in [1,3]:
            t=np.arange(int(.14*SR))/SR
            brush=rng.normal(0,1,len(t)).astype(np.float32)
            brush=np.convolve(brush,np.ones(4)/4,'same')
            brush*=np.exp(-t*32)*np.minimum(t/.005,1)
            put(brush,at+pos*beat,.045*drum_gain,-.15)
    # Gentle saturation and headroom. The arrangement returns to its opening harmony.
    mix=np.tanh(mix*1.8)*.78
    with sf.SoundFile(OUT/f'{state}_{variant}.ogg', 'w', samplerate=SR, channels=2, format='OGG', subtype='VORBIS') as audio:
        for start in range(0,len(mix),SR):
            audio.write(mix[start:start+SR])
    print(state,variant,round(duration,1),'seconds',flush=True)

for state in STATES:
    for variant in ['default','lofi','arcade']:
        render(state,variant)
