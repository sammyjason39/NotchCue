import AVFoundation
import Foundation

/// Reads RMS + peak from any PCM buffer format.
enum AudioLevelReader {
    static func levels(from buffer: AVAudioPCMBuffer) -> (rms: Double, peak: Double) {
        let frames = Int(buffer.frameLength)
        let channels = Int(buffer.format.channelCount)
        guard frames > 0, channels > 0 else { return (0, 0) }

        var sum: Double = 0
        var peak: Double = 0
        var count = 0

        switch buffer.format.commonFormat {
        case .pcmFormatFloat32:
            guard let data = buffer.floatChannelData else { return (0, 0) }
            for ch in 0..<channels {
                for i in 0..<frames {
                    let s = Double(data[ch][i])
                    sum += s * s
                    peak = max(peak, abs(s))
                    count += 1
                }
            }
        case .pcmFormatInt16:
            guard let data = buffer.int16ChannelData else { return (0, 0) }
            for ch in 0..<channels {
                for i in 0..<frames {
                    let s = Double(data[ch][i]) / 32768.0
                    sum += s * s
                    peak = max(peak, abs(s))
                    count += 1
                }
            }
        case .pcmFormatInt32:
            guard let data = buffer.int32ChannelData else { return (0, 0) }
            for ch in 0..<channels {
                for i in 0..<frames {
                    let s = Double(data[ch][i]) / 2147483648.0
                    sum += s * s
                    peak = max(peak, abs(s))
                    count += 1
                }
            }
        default:
            if let data = buffer.floatChannelData {
                for ch in 0..<channels {
                    for i in 0..<frames {
                        let s = Double(data[ch][i])
                        sum += s * s
                        peak = max(peak, abs(s))
                        count += 1
                    }
                }
            }
        }

        guard count > 0 else { return (0, 0) }
        let rms = sqrt(sum / Double(count))
        // Blend peak — speech triggers more reliably on quiet mics
        let combined = max(rms, peak * 0.45)
        return (rms, combined)
    }
}
