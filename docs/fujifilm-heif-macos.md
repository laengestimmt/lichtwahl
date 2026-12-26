# Slow Fujifilm HIF thumbnails in Apple Photos and Image Capture on macOS

## Recognize the symptom

A camera card mounts and files can be copied normally, yet thumbnails in the Photos import view appear one by one, roughly two per second. Apple's Image Capture (“Digitale Bilder”) can exhibit the same delay. The case studied here involved 10-bit Fujifilm X-T6 HEIF originals with a .HIF extension, approximately 40 MP, on an exFAT SDXC card. The symptom concerns the camera import view before import. Slow iCloud synchronization or full-resolution rendering after import may have different causes.

## Diagnostic evidence

The camera service mscamerad-xpc handled thumbnail requests for both apps. The following strings summarize recurring log entries. They are search terms and contain no file paths or photo identifiers.

~~~text
[subImage] searching
[subImage] none
[subImage] decode full
CMPhotoDecompressionContainer+HEIF
signalled err=-15476
HEIF to JPEG recode failed
[subImage] response
~~~

In one local comparison, the median interval between request and response was about 490 ms in Photos (104 completed requests for 64 px) and 509 ms in Image Capture (32 requests for 160 px). In all 136 cases the recode failed and the service still returned data. These are service times, not end-to-end UI timings. The apps requested different sizes and the runs were separate.

A separate ImageIO test requested thumbnails with both creation-from-full-image flags disabled. Both target sizes succeeded. The HIF containers held three JPEG items linked to the primary image by thmb references. All three sizes decoded independently. Thus the service's “none” message alone does not establish that thumbnails are missing. The evidence suggests an expensive fallback in the shared camera-import path. It does not establish the exact meaning of -15476, a specific firmware defect, or a universal macOS bug.

## Triage for a similar report

1. If there are I/O errors, disconnects, a camera card warning or unreadable files, prioritize a verified backup. Do not format a card to diagnose slow previews.
2. Compare the same card in Photos and Image Capture. Distinguish initial file enumeration from individual thumbnail requests. Compare original file copies to the SSD and cached repeat runs separately.
3. For a short local trace while opening the import view, run the command below and stop with Control-C. Logs may contain filenames and private metadata. Do not publish raw traces.
4. Match requests and responses for the same file and process. A failed recode by itself is insufficient evidence. Check for slow responses and readable embedded JPEGs.
5. Test a folder of copied originals with the preview test described in the README. A failed strict test may simply mean a different container layout. Compare a camera JPEG sample when available. JPEGs converted later may have different embedded previews.

~~~sh
/usr/bin/log stream --style compact --level info --predicate 'process == "mscamerad-xpc" AND (eventMessage CONTAINS[c] "subImage" OR eventMessage CONTAINS[c] "HEIF" OR eventMessage CONTAINS[c] "15476")'
~~~

## What Lichtwahl does

Lichtwahl/Core/Preview.swift reads the HEIF meta box, checks the primary image, JPEG item types, thmb links and iloc byte ranges. For the tested layout it reads item 513 (640 × 480) for the grid and 512 (1920 × 1280) for the viewer. Item 514 is a 160 × 120 preview. These IDs are layout-specific. The square grid trims padding in the small JPEG. For other layouts the app can fall back to ImageIO, which may decode the full image and be slower.

Only previews are cropped. Lichtwahl/Library.swift passes the selected original file URL to PhotoKit as a photo resource with shouldMoveFile disabled. No preview JPEG is used as the import source. The tool bypasses the slow preview path without changing Apple's apps. It does not repair storage media.

[Apple ImageIO thumbnail options](https://developer.apple.com/documentation/imageio/kcgimagesourcecreatethumbnailfromimageifabsent) · [PhotoKit asset creation](https://developer.apple.com/documentation/photos/phassetcreationrequest)
