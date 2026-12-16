import CoreAudio
var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
var dev = AudioDeviceID(0); var size = UInt32(MemoryLayout<AudioDeviceID>.size)
guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev) == noErr else { exit(2) }
var running = UInt32(0); size = UInt32(MemoryLayout<UInt32>.size)
addr.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
guard AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &running) == noErr else { exit(2) }
exit(running != 0 ? 0 : 1)
