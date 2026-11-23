import React, { useEffect, useRef, useState } from 'react';
import { Camera, RefreshCw, AlertCircle } from 'lucide-react';

interface WebcamCaptureProps {
  onCapture: (blob: Blob) => void;
  isProcessing: boolean;
}

export const WebcamCapture: React.FC<WebcamCaptureProps> = ({ onCapture, isProcessing }) => {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const [stream, setStream] = useState<MediaStream | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [isReady, setIsReady] = useState(false);

  const startCamera = async () => {
    setError(null);
    setIsReady(false);
    try {
      if (stream) {
        stream.getTracks().forEach((track) => track.stop());
      }

      const mediaStream = await navigator.mediaDevices.getUserMedia({
        video: {
          width: { ideal: 640 },
          height: { ideal: 480 },
          facingMode: 'user',
        },
        audio: false,
      });

      setStream(mediaStream);
      if (videoRef.current) {
        videoRef.current.srcObject = mediaStream;
        videoRef.current.onloadedmetadata = () => {
          videoRef.current?.play();
          setIsReady(true);
        };
      }
    } catch (err: unknown) {
      if (err instanceof DOMException && (err.name === 'NotAllowedError' || err.name === 'PermissionDeniedError')) {
        setError('Camera permission was denied. Please allow camera access in your browser settings to proceed.');
      } else {
        setError('Unable to access camera. Please check that a webcam is connected and enabled.');
      }
    }
  };

  useEffect(() => {
    startCamera();
    return () => {
      if (stream) {
        stream.getTracks().forEach((track) => track.stop());
      }
    };
  }, []);

  const takePhoto = () => {
    if (!videoRef.current || !isReady || isProcessing) return;

    const video = videoRef.current;
    const canvas = document.createElement('canvas');
    canvas.width = video.videoWidth || 640;
    canvas.height = video.videoHeight || 480;

    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    // Flip horizontally for natural mirror effect
    ctx.translate(canvas.width, 0);
    ctx.scale(-1, 1);
    ctx.drawImage(video, 0, 0, canvas.width, canvas.height);

    canvas.toBlob(
      (blob) => {
        if (blob) {
          onCapture(blob);
        }
      },
      'image/jpeg',
      0.92
    );
  };

  return (
    <div className="flex flex-col items-center">
      {/* Video Viewfinder */}
      <div className="relative w-64 h-64 md:w-72 md:h-72 rounded-full overflow-hidden border-4 border-[#1D4ED8] bg-black shadow-inner flex items-center justify-center">
        {error ? (
          <div className="p-4 text-center text-white flex flex-col items-center">
            <AlertCircle className="w-10 h-10 text-red-400 mb-2" />
            <p className="text-xs">{error}</p>
            <button
              onClick={startCamera}
              className="mt-3 inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold bg-white text-gray-900 rounded-full hover:bg-gray-100"
            >
              <RefreshCw className="w-3.5 h-3.5" /> Retry Camera
            </button>
          </div>
        ) : (
          <>
            <video
              ref={videoRef}
              autoPlay
              playsInline
              muted
              className="w-full h-full object-cover -scale-x-100"
            />
            {/* Alignment Guide Circle */}
            <div className="absolute inset-4 rounded-full border border-dashed border-white/40 pointer-events-none" />
            {!isReady && !error && (
              <div className="absolute inset-0 bg-gray-900 flex items-center justify-center text-white text-xs">
                Starting camera...
              </div>
            )}
          </>
        )}
      </div>

      <p className="mt-3 text-xs text-[#6B7280] text-center max-w-xs">
        Position your face inside the circle in good lighting, then click Capture to complete verification.
      </p>

      {/* Capture Button */}
      <div className="mt-5 w-full flex justify-center">
        <button
          type="button"
          disabled={!isReady || isProcessing || !!error}
          onClick={takePhoto}
          className="inline-flex items-center justify-center gap-2 px-6 py-3 bg-[#1D4ED8] hover:bg-[#1E40AF] disabled:bg-gray-300 disabled:cursor-not-allowed text-white font-semibold rounded-xl shadow-sm transition-colors text-sm w-full max-w-xs"
        >
          {isProcessing ? (
            <>
              <RefreshCw className="w-4 h-4 animate-spin" />
              Verifying face...
            </>
          ) : (
            <>
              <Camera className="w-4 h-4" />
              Capture & Verify
            </>
          )}
        </button>
      </div>
    </div>
  );
};
