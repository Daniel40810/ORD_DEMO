# Kompatibilit&auml;tsmatrix: jede Methode

Stand 22.12.2026 21:38, Datenbank 21.3.0.0.0, ORDX 0.7.2. Erzeugt von `install/matrix.sql`, nicht von Hand &auml;ndern.

Der &Uuml;berblick mit Formaten und Regeln steht in [KOMPATIBILITAET.md](KOMPATIBILITAET.md). Hier steht je Methode von Oracle Multimedia, was sie in dieser Datenbank tut, was sie in ORDX ersetzt und welche Teile des Selbsttests den Ersatz rufen. Konstruktoren z&auml;hlen nicht mit.

- **wirft:** Die Methode bricht ab; bei Oracle Multimedia mit seiner eigenen Ausnahme (`SQLCODE` 1).
- **ohne Wirkung:** Sie l&auml;uft ohne Fehler und liefert nichts (NULL).
- **Fassungen:** Methoden gleichen Namens mit anderen Angaben. Gepr&uuml;ft ist der Name, nicht jede einzelne Fassung.

| Oracle | ORDX | Methoden | Fassungen | in dieser Datenbank | ersetzt | gepr&uuml;ft |
|---|---|---:|---:|---|---:|---:|
| `ORDSource` | `ORDX_SOURCE` | 25 | 27 | wirft | 25 | 25 |
| `ORDImage` | `ORDX_IMAGE` | 40 | 63 | wirft | 40 | 40 |
| `ORDAudio` | `ORDX_AUDIO` | 61 | 70 | wirft | 61 | 61 |
| `ORDVideo` | `ORDX_VIDEO` | 66 | 75 | wirft | 66 | 66 |
| `ORDDoc` | `ORDX_DOC` | 31 | 38 | wirft | 31 | 31 |
| `ORD_IMAGE` | `ORDX_IMAGE` | 17 | 48 | wirft | 17 | 17 |
| `ORD_AUDIO` | `ORDX_AUDIO` | 3 | 7 | wirft | 3 | 3 |
| `ORD_VIDEO` | `ORDX_VIDEO` | 3 | 7 | wirft | 3 | 3 |
| `ORD_DOC` | `ORDX_DOC` | 3 | 7 | wirft | 3 | 3 |
| `SI_StillImage` | `ORDX_SI` | 11 | 12 | wirft | 11 | 11 |
| `SI_Color` | `ORDX_SI` | 1 | 1 | wirft | 1 | 1 |
| `SI_AverageColor` | `ORDX_SI` | 1 | 1 | wirft | 1 | 1 |
| `SI_ColorHistogram` | `ORDX_SI` | 2 | 2 | wirft | 2 | 2 |
| `SI_PositionalColor` | `ORDX_SI` | 1 | 1 | wirft | 1 | 1 |
| `SI_Texture` | `ORDX_SI` | 1 | 1 | wirft | 1 | 1 |
| `SI_FeatureList` | `ORDX_SI` | 10 | 13 | wirft | 10 | 10 |
| `SI_...` | `ORDX_SI` | 39 | 39 | wirft | 39 | 39 |

## ORDSource

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_SOURCE` | Testteile |
|---|---:|---|---|---|
| `clearLocal` | 1 | wirft | `clear_local` | 107 |
| `close` | 1 | wirft | `close` | 95 |
| `deleteLocalContent` | 1 | wirft | `delete_local_content` | 95 |
| `export` | 1 | wirft | `export (2)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `getBfile` | 1 | wirft | `get_bfile` | 92 |
| `getContentInTempLob` | 1 | wirft | `get_content_in_temp_lob` | 95 |
| `getContentLength` | 1 | wirft | `get_content_length` | 92 |
| `getLocalContent` | 1 | wirft | `get_local_content` | 107 |
| `getSourceAddress` | 1 | wirft | `get_source_address` | 95 |
| `getSourceInformation` | 1 | wirft | `get_source_information` | 92, 107 |
| `getSourceLocation` | 1 | wirft | `get_source_location` | 92 |
| `getSourceName` | 1 | wirft | `get_source_name` | 92 |
| `getSourceType` | 1 | wirft | `get_source_type` | 107 |
| `getUpdateTime` | 1 | wirft | `get_update_time` | 107 |
| `import` | 2 | wirft | `import (2)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `importFrom` | 2 | wirft | `import_from (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `isLocal` | 1 | wirft | `is_local` | 92, 107 |
| `open` | 1 | wirft | `open` | 95 |
| `processCommand` | 1 | wirft | `process_command`; Plug-ins gibt es nicht: meldet ORA-20706 | 95 |
| `read` | 1 | wirft | `read` | 95 |
| `setLocal` | 1 | wirft | `set_local` | 107 |
| `setSourceInformation` | 1 | wirft | `set_source_information` | 107 |
| `setUpdateTime` | 1 | wirft | `set_update_time` | 107 |
| `trim` | 1 | wirft | `trim` | 95 |
| `write` | 1 | wirft | `write` | 95 |

## ORDImage

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_IMAGE` | Testteile |
|---|---:|---|---|---|
| `applyWatermark` | 6 | wirft | `apply_watermark (6)` | 98 |
| `checkProperties` | 1 | wirft | `check_properties` | 93 |
| `clearLocal` | 1 | wirft | `clear_local` | 93 |
| `closeSource` | 1 | wirft | `close_source` | 95 |
| `copy` | 1 | wirft | `copy` | 95 |
| `deleteContent` | 1 | wirft | `delete_content` | 93 |
| `export` | 2 | wirft | `export (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `getBfile` | 1 | wirft | `get_bfile` | 107 |
| `getCompressionFormat` | 1 | wirft | `get_compression_format` | 93 |
| `getContent` | 1 | wirft | `get_content` | 93 |
| `getContentFormat` | 1 | wirft | `get_content_format` | 93 |
| `getContentLength` | 1 | wirft | `get_content_length` | 93 |
| `getFileFormat` | 1 | wirft | `get_file_format` | 93 |
| `getHeight` | 1 | wirft | `get_height` | 93 |
| `getMetadata` | 3 | wirft | `get_metadata (3)` | 102, 103, 107 |
| `getMimeType` | 1 | wirft | `get_mime_type` | 93, 107 |
| `getProperties` | 4 | wirft | `get_properties (6)` | 95, 98 |
| `getSource` | 1 | wirft | `get_source` | 93 |
| `getSourceLocation` | 1 | wirft | `get_source_location` | 107 |
| `getSourceName` | 1 | wirft | `get_source_name` | 93 |
| `getSourceType` | 1 | wirft | `get_source_type` | 107 |
| `getUpdateTime` | 1 | wirft | `get_update_time` | 93, 107 |
| `getWidth` | 1 | wirft | `get_width` | 93 |
| `import` | 1 | wirft | `import`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `importFrom` | 3 | wirft | `import_from (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `init` | 2 | wirft | `init (2)` | 93, 95, 98, 100, 107 |
| `isLocal` | 1 | wirft | `is_local` | 93 |
| `openSource` | 1 | wirft | `open_source` | 95 |
| `process` | 3 | wirft | `process (3)`; ohne channelOrder, pixelOrder und inputChannels: ORA-20706 | 98 |
| `processCopy` | 5 | wirft | `process_copy (5)`; ohne channelOrder, pixelOrder und inputChannels: ORA-20706 | 98, 102 |
| `processSourceCommand` | 1 | wirft | `process_source_command`; Plug-ins gibt es nicht: meldet ORA-20706 | 95 |
| `putMetadata` | 3 | wirft | `put_metadata (3)` | 102 |
| `readFromSource` | 1 | wirft | `read_from_source` | 95 |
| `setLocal` | 1 | wirft | `set_local` | 93 |
| `setMimeType` | 1 | wirft | `set_mime_type` | 93, 107 |
| `setProperties` | 2 | wirft | `set_properties (2)`; ohne die Fassung mit description (Rohpixel ohne Kopf): nicht vorgesehen | 93, 95 |
| `setSource` | 1 | wirft | `set_source` | 93 |
| `setUpdateTime` | 1 | wirft | `set_update_time` | 93, 107 |
| `trimSource` | 1 | wirft | `trim_source` | 95 |
| `writeToSource` | 1 | wirft | `write_to_source` | 95 |

## ORDAudio

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_AUDIO` | Testteile |
|---|---:|---|---|---|
| `appendToComments` | 1 | wirft | `append_to_comments` | 94 |
| `checkProperties` | 1 | wirft | `check_properties` | 94 |
| `clearLocal` | 1 | wirft | `clear_local` | 107 |
| `closeSource` | 1 | wirft | `close_source` | 95 |
| `compareComments` | 1 | wirft | `compare_comments` | 94 |
| `copyCommentsOut` | 1 | wirft | `copy_comments_out` | 94 |
| `deleteComments` | 1 | wirft | `delete_comments` | 94 |
| `deleteContent` | 1 | wirft | `delete_content` | 107 |
| `eraseFromComments` | 1 | wirft | `erase_from_comments` | 94 |
| `export` | 2 | wirft | `export (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `getAllAttributes` | 1 | wirft | `get_all_attributes` | 94 |
| `getAttribute` | 1 | wirft | `get_attribute` | 94 |
| `getAudioDuration` | 1 | wirft | `get_audio_duration` | 94, 107 |
| `getBfile` | 1 | wirft | `get_bfile` | 107 |
| `getCommentLength` | 1 | wirft | `get_comment_length` | 94 |
| `getCompressionType` | 1 | wirft | `get_compression_type` | 94, 107 |
| `getContent` | 1 | wirft | `get_content` | 107 |
| `getContentInLob` | 1 | wirft | `get_content_in_lob` | 94 |
| `getContentLength` | 2 | wirft | `get_content_length` | 94 |
| `getDescription` | 1 | wirft | `get_description` | 94 |
| `getEncoding` | 1 | wirft | `get_encoding` | 94, 107 |
| `getFormat` | 1 | wirft | `get_format` | 94, 107 |
| `getMimeType` | 1 | wirft | `get_mime_type` | 94, 107 |
| `getNumberOfChannels` | 1 | wirft | `get_number_of_channels` | 94, 107 |
| `getProperties` | 4 | wirft | `get_properties (6)` | 95 |
| `getSampleSize` | 1 | wirft | `get_sample_size` | 94, 107 |
| `getSamplingRate` | 1 | wirft | `get_sampling_rate` | 94, 107 |
| `getSource` | 1 | wirft | `get_source` | 94 |
| `getSourceLocation` | 1 | wirft | `get_source_location` | 107 |
| `getSourceName` | 1 | wirft | `get_source_name` | 94 |
| `getSourceType` | 1 | wirft | `get_source_type` | 107 |
| `getUpdateTime` | 1 | wirft | `get_update_time` | 94, 107 |
| `import` | 1 | wirft | `import`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 107 |
| `importFrom` | 3 | wirft | `import_from (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `init` | 2 | wirft | `init (2)` | 94, 95, 107 |
| `isLocal` | 1 | wirft | `is_local` | 94, 107 |
| `loadCommentsFromFile` | 1 | wirft | `load_comments_from_file` | 94 |
| `locateInComments` | 1 | wirft | `locate_in_comments` | 94 |
| `openSource` | 1 | wirft | `open_source` | 95 |
| `processAudioCommand` | 1 | wirft | `process_audio_command`; Plug-ins gibt es nicht: meldet ORA-20706 | 94 |
| `processSourceCommand` | 1 | wirft | `process_source_command`; Plug-ins gibt es nicht: meldet ORA-20706 | 107 |
| `readFromComments` | 1 | wirft | `read_from_comments` | 94 |
| `readFromSource` | 1 | wirft | `read_from_source` | 95 |
| `setAudioDuration` | 1 | wirft | `set_audio_duration` | 107 |
| `setCompressionType` | 1 | wirft | `set_compression_type` | 107 |
| `setDescription` | 1 | wirft | `set_description` | 94 |
| `setEncoding` | 1 | wirft | `set_encoding` | 107 |
| `setFormat` | 1 | wirft | `set_format` | 94 |
| `setKnownAttributes` | 1 | wirft | `set_known_attributes` | 94 |
| `setLocal` | 1 | wirft | `set_local` | 107 |
| `setMimeType` | 1 | wirft | `set_mime_type` | 107 |
| `setNumberOfChannels` | 1 | wirft | `set_number_of_channels` | 107 |
| `setProperties` | 2 | wirft | `set_properties (3)` | 94, 95, 107 |
| `setSampleSize` | 1 | wirft | `set_sample_size` | 107 |
| `setSamplingRate` | 1 | wirft | `set_sampling_rate` | 94 |
| `setSource` | 1 | wirft | `set_source` | 94 |
| `setUpdateTime` | 1 | wirft | `set_update_time` | 94, 107 |
| `trimComments` | 1 | wirft | `trim_comments` | 94 |
| `trimSource` | 1 | wirft | `trim_source` | 95 |
| `writeToComments` | 1 | wirft | `write_to_comments` | 94 |
| `writeToSource` | 1 | wirft | `write_to_source` | 95 |

## ORDVideo

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_VIDEO` | Testteile |
|---|---:|---|---|---|
| `appendToComments` | 1 | wirft | `append_to_comments` | 94, 107 |
| `checkProperties` | 1 | wirft | `check_properties` | 94 |
| `clearLocal` | 1 | wirft | `clear_local` | 107 |
| `closeSource` | 1 | wirft | `close_source` | 95 |
| `compareComments` | 1 | wirft | `compare_comments` | 107 |
| `copyCommentsOut` | 1 | wirft | `copy_comments_out` | 107 |
| `deleteComments` | 1 | wirft | `delete_comments` | 94 |
| `deleteContent` | 1 | wirft | `delete_content` | 107 |
| `eraseFromComments` | 1 | wirft | `erase_from_comments` | 107 |
| `export` | 2 | wirft | `export (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `getAllAttributes` | 1 | wirft | `get_all_attributes` | 94 |
| `getAttribute` | 1 | wirft | `get_attribute` | 94 |
| `getBfile` | 1 | wirft | `get_bfile` | 107 |
| `getBitRate` | 1 | wirft | `get_bit_rate` | 94 |
| `getCommentLength` | 1 | wirft | `get_comment_length` | 94, 107 |
| `getCompressionType` | 1 | wirft | `get_compression_type` | 94, 107 |
| `getContent` | 1 | wirft | `get_content` | 107 |
| `getContentInLob` | 1 | wirft | `get_content_in_lob` | 107 |
| `getContentLength` | 2 | wirft | `get_content_length` | 107 |
| `getDescription` | 1 | wirft | `get_description` | 107 |
| `getFormat` | 1 | wirft | `get_format` | 94, 107 |
| `getFrameRate` | 1 | wirft | `get_frame_rate` | 94, 107 |
| `getFrameResolution` | 1 | wirft | `get_frame_resolution` | 94, 107 |
| `getFrameSize` | 1 | wirft | `get_frame_size` | 94 |
| `getMimeType` | 1 | wirft | `get_mime_type` | 107 |
| `getNumberOfColors` | 1 | wirft | `get_number_of_colors` | 94, 107 |
| `getNumberOfFrames` | 1 | wirft | `get_number_of_frames` | 94, 107 |
| `getProperties` | 4 | wirft | `get_properties (6)` | 95 |
| `getSource` | 1 | wirft | `get_source` | 107 |
| `getSourceLocation` | 1 | wirft | `get_source_location` | 107 |
| `getSourceName` | 1 | wirft | `get_source_name` | 107 |
| `getSourceObject` | 1 | wirft | `get_source_object` | 95 |
| `getSourceType` | 1 | wirft | `get_source_type` | 107 |
| `getUpdateTime` | 1 | wirft | `get_update_time` | 107 |
| `getVideoDuration` | 1 | wirft | `get_video_duration` | 94, 107 |
| `import` | 1 | wirft | `import`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `importFrom` | 3 | wirft | `import_from (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `init` | 2 | wirft | `init (2)` | 94, 95, 107 |
| `isLocal` | 1 | wirft | `is_local` | 94, 107 |
| `loadCommentsFromFile` | 1 | wirft | `load_comments_from_file` | 107 |
| `locateInComments` | 1 | wirft | `locate_in_comments` | 107 |
| `openSource` | 1 | wirft | `open_source` | 95 |
| `processSourceCommand` | 1 | wirft | `process_source_command`; Plug-ins gibt es nicht: meldet ORA-20706 | 107 |
| `processVideoCommand` | 1 | wirft | `process_video_command`; Plug-ins gibt es nicht: meldet ORA-20706 | 94 |
| `readFromComments` | 1 | wirft | `read_from_comments` | 107 |
| `readFromSource` | 1 | wirft | `read_from_source` | 95 |
| `setBitRate` | 1 | wirft | `set_bit_rate` | 94 |
| `setCompressionType` | 1 | wirft | `set_compression_type` | 107 |
| `setDescription` | 1 | wirft | `set_description` | 107 |
| `setFormat` | 1 | wirft | `set_format` | 107 |
| `setFrameRate` | 1 | wirft | `set_frame_rate` | 107 |
| `setFrameResolution` | 1 | wirft | `set_frame_resolution` | 107 |
| `setFrameSize` | 1 | wirft | `set_frame_size` | 94 |
| `setKnownAttributes` | 1 | wirft | `set_known_attributes` | 94 |
| `setLocal` | 1 | wirft | `set_local` | 107 |
| `setMimeType` | 1 | wirft | `set_mime_type` | 107 |
| `setNumberOfColors` | 1 | wirft | `set_number_of_colors` | 107 |
| `setNumberOfFrames` | 1 | wirft | `set_number_of_frames` | 107 |
| `setProperties` | 2 | wirft | `set_properties (3)` | 94, 95 |
| `setSource` | 1 | wirft | `set_source` | 107 |
| `setUpdateTime` | 1 | wirft | `set_update_time` | 107 |
| `setVideoDuration` | 1 | wirft | `set_video_duration` | 107 |
| `trimComments` | 1 | wirft | `trim_comments` | 107 |
| `trimSource` | 1 | wirft | `trim_source` | 95 |
| `writeToComments` | 1 | wirft | `write_to_comments` | 107 |
| `writeToSource` | 1 | wirft | `write_to_source` | 95 |

## ORDDoc

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_DOC` | Testteile |
|---|---:|---|---|---|
| `clearLocal` | 1 | wirft | `clear_local` | 107 |
| `closeSource` | 1 | wirft | `close_source` | 95 |
| `deleteContent` | 1 | wirft | `delete_content` | 107 |
| `export` | 2 | wirft | `export (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `getBfile` | 1 | wirft | `get_bfile` | 107 |
| `getContent` | 1 | wirft | `get_content` | 107 |
| `getContentInLob` | 1 | wirft | `get_content_in_lob` | 94 |
| `getContentLength` | 1 | wirft | `get_content_length` | 94 |
| `getFormat` | 1 | wirft | `get_format` | 94 |
| `getMimeType` | 1 | wirft | `get_mime_type` | 94, 107 |
| `getProperties` | 4 | wirft | `get_properties (6)` | 95 |
| `getSource` | 1 | wirft | `get_source` | 107 |
| `getSourceLocation` | 1 | wirft | `get_source_location` | 107 |
| `getSourceName` | 1 | wirft | `get_source_name` | 107 |
| `getSourceType` | 1 | wirft | `get_source_type` | 107 |
| `getUpdateTime` | 1 | wirft | `get_update_time` | 94, 107 |
| `import` | 1 | wirft | `import`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 107 |
| `importFrom` | 3 | wirft | `import_from (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `init` | 2 | wirft | `init (2)` | 94, 95, 107 |
| `isLocal` | 1 | wirft | `is_local` | 94, 107 |
| `openSource` | 1 | wirft | `open_source` | 95 |
| `processSourceCommand` | 1 | wirft | `process_source_command`; Plug-ins gibt es nicht: meldet ORA-20706 | 94 |
| `readFromSource` | 1 | wirft | `read_from_source` | 95 |
| `setFormat` | 1 | wirft | `set_format` | 94 |
| `setLocal` | 1 | wirft | `set_local` | 107 |
| `setMimeType` | 1 | wirft | `set_mime_type` | 107 |
| `setProperties` | 1 | wirft | `set_properties (3)` | 94, 95 |
| `setSource` | 1 | wirft | `set_source` | 107 |
| `setUpdateTime` | 1 | wirft | `set_update_time` | 94, 107 |
| `trimSource` | 1 | wirft | `trim_source` | 95 |
| `writeToSource` | 1 | wirft | `write_to_source` | 95 |

## ORD_IMAGE (Paket)

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_IMAGE` | Testteile |
|---|---:|---|---|---|
| `applyWatermark` | 4 | wirft | `apply_watermark (6)` | 98 |
| `convert` | 3 | wirft | `convert (3)` | 98 |
| `crop` | 3 | wirft | `crop (3)` | 98 |
| `export` | 1 | wirft | `export (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `flip` | 3 | wirft | `flip (3)` | 98 |
| `getMetadata` | 2 | wirft | `get_metadata (3)` | 102, 103, 107 |
| `getProperties` | 4 | wirft | `get_properties (6)` | 95, 98 |
| `grayscale` | 3 | wirft | `grayscale (3)` | 98 |
| `importFrom` | 2 | wirft | `import_from (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `mirror` | 3 | wirft | `mirror (3)` | 98 |
| `page` | 3 | wirft | `page (3)` | 98 |
| `process` | 1 | wirft | `process (3)`; ohne channelOrder, pixelOrder und inputChannels: ORA-20706 | 98 |
| `processCopy` | 2 | wirft | `process_copy (5)`; ohne channelOrder, pixelOrder und inputChannels: ORA-20706 | 98, 102 |
| `putMetadata` | 2 | wirft | `put_metadata (3)` | 102 |
| `rotate` | 3 | wirft | `rotate (3)` | 98 |
| `scale` | 6 | wirft | `scale (6)` | 98 |
| `thumbnail` | 3 | wirft | `thumbnail (3)` | 98, 102 |

## ORD_AUDIO (Paket)

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_AUDIO` | Testteile |
|---|---:|---|---|---|
| `export` | 1 | wirft | `export (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `getProperties` | 4 | wirft | `get_properties (6)` | 95 |
| `importFrom` | 2 | wirft | `import_from (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |

## ORD_VIDEO (Paket)

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_VIDEO` | Testteile |
|---|---:|---|---|---|
| `export` | 1 | wirft | `export (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `getProperties` | 4 | wirft | `get_properties (6)` | 95 |
| `importFrom` | 2 | wirft | `import_from (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |

## ORD_DOC (Paket)

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_DOC` | Testteile |
|---|---:|---|---|---|
| `export` | 1 | wirft | `export (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |
| `getProperties` | 4 | wirft | `get_properties (6)` | 95 |
| `importFrom` | 2 | wirft | `import_from (3)`; nur FILE; HTTP bleibt ein Verweis: ORA-20706 | 95 |

## SI_StillImage

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_SI` | Testteile |
|---|---:|---|---|---|
| `SI_ChangeFormat` | 1 | wirft | `si_change_format` | 100 |
| `SI_ClearFeatures` | 1 | wirft | `si_clear_features` | 100 |
| `SI_Content` | 1 | wirft | `si_content` | 100 |
| `SI_ContentLength` | 1 | wirft | `si_content_length` | 100 |
| `SI_Format` | 1 | wirft | `si_format` | 100, 107 |
| `SI_Height` | 1 | wirft | `si_height` | 100, 107 |
| `SI_InitFeatures` | 1 | wirft | `si_init_features` | 100 |
| `SI_RetainFeatures` | 1 | wirft | `si_retain_features` | 100 |
| `SI_SetContent` | 1 | wirft | `si_set_content` | 100 |
| `SI_Thumbnail` | 2 | wirft | `si_thumbnail (2)` | 100 |
| `SI_Width` | 1 | wirft | `si_width` | 100, 107 |

## SI_Color

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_SI` | Testteile |
|---|---:|---|---|---|
| `SI_RGBColor` | 1 | wirft | `si_rgb_color` | 107 |

## SI_AverageColor

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_SI` | Testteile |
|---|---:|---|---|---|
| `SI_Score` | 1 | wirft | `si_score (5)` | 100 |

## SI_ColorHistogram

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_SI` | Testteile |
|---|---:|---|---|---|
| `SI_Append` | 1 | wirft | `si_append` | 100 |
| `SI_Score` | 1 | wirft | `si_score (5)` | 100 |

## SI_PositionalColor

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_SI` | Testteile |
|---|---:|---|---|---|
| `SI_Score` | 1 | wirft | `si_score (5)` | 100 |

## SI_Texture

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_SI` | Testteile |
|---|---:|---|---|---|
| `SI_Score` | 1 | wirft | `si_score (5)` | 100 |

## SI_FeatureList

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_SI` | Testteile |
|---|---:|---|---|---|
| `SI_AvgClrFtr` | 1 | wirft | `si_avg_clr_ftr` | 107 |
| `SI_AvgClrFtrWght` | 1 | wirft | `si_avg_clr_ftr_wght` | 100 |
| `SI_ClrHstgrFtr` | 1 | wirft | `si_clr_hstgr_ftr` | 107 |
| `SI_ClrHstgrFtrWght` | 1 | wirft | `si_clr_hstgr_ftr_wght` | 100 |
| `SI_PstnlClrFtr` | 1 | wirft | `si_pstnl_clr_ftr` | 107 |
| `SI_PstnlClrFtrWght` | 1 | wirft | `si_pstnl_clr_ftr_wght` | 100 |
| `SI_Score` | 1 | wirft | `si_score (5)` | 100 |
| `SI_SetFeature` | 4 | wirft | `si_set_feature (4)` | 100 |
| `SI_TextureFtr` | 1 | wirft | `si_texture_ftr` | 107 |
| `SI_TextureFtrWght` | 1 | wirft | `si_texture_ftr_wght` | 100 |

## SI_... (Funktionen)

| Methode | Fassungen | in dieser Datenbank | Ersatz in `ORDX_SI` | Testteile |
|---|---:|---|---|---|
| `ORA_SI_MkStillImage` | 1 | wirft | `ora_si_mk_still_image` | 100 |
| `SI_AppendClrHstgr` | 1 | wirft | `si_append_clr_hstgr` | 100 |
| `SI_ArrayClrHstgr` | 1 | wirft | `si_array_clr_hstgr` | 100 |
| `SI_ChgContent` | 1 | wirft | `si_chg_content` | 107 |
| `SI_ConvertFormat` | 1 | wirft | `si_convert_format` | 100 |
| `SI_FindAvgClr` | 1 | wirft | `si_find_avg_clr` | 100 |
| `SI_FindClrHstgr` | 1 | wirft | `si_find_clr_hstgr` | 100 |
| `SI_FindPstnlClr` | 1 | wirft | `si_find_pstnl_clr` | 100, 107 |
| `SI_FindTexture` | 1 | wirft | `si_find_texture` | 100, 107 |
| `SI_GetAvgClrFtr` | 1 | wirft | `si_get_avg_clr_ftr` | 107 |
| `SI_GetAvgClrFtrW` | 1 | wirft | `si_get_avg_clr_ftr_w` | 100 |
| `SI_GetClrHstgrFtr` | 1 | wirft | `si_get_clr_hstgr_ftr` | 100 |
| `SI_GetClrHstgrFtrW` | 1 | wirft | `si_get_clr_hstgr_ftr_w` | 100, 107 |
| `SI_GetContent` | 1 | wirft | `si_get_content` | 100 |
| `SI_GetContentLngth` | 1 | wirft | `si_get_content_lngth` | 100 |
| `SI_GetFormat` | 1 | wirft | `si_get_format` | 100 |
| `SI_GetHeight` | 1 | wirft | `si_get_height` | 100 |
| `SI_GetPstnlClrFtr` | 1 | wirft | `si_get_pstnl_clr_ftr` | 107 |
| `SI_GetPstnlClrFtrW` | 1 | wirft | `si_get_pstnl_clr_ftr_w` | 100, 107 |
| `SI_GetSizedThmbnl` | 1 | wirft | `si_get_sized_thmbnl (4)` | 98, 100 |
| `SI_GetTextureFtr` | 1 | wirft | `si_get_texture_ftr` | 100 |
| `SI_GetTextureFtrW` | 1 | wirft | `si_get_texture_ftr_w` | 100, 107 |
| `SI_GetThmbnl` | 1 | wirft | `si_get_thmbnl (4)` | 98, 100 |
| `SI_GetWidth` | 1 | wirft | `si_get_width` | 100 |
| `SI_MkAvgClr` | 1 | wirft | `si_mk_avg_clr` | 100, 107 |
| `SI_MkClrHstgr` | 1 | wirft | `si_mk_clr_hstgr` | 100, 107 |
| `SI_MkFtrList` | 1 | wirft | `si_mk_ftr_list` | 100, 107 |
| `SI_MkRGBClr` | 1 | wirft | `si_mk_rgb_clr` | 100 |
| `SI_MkStillImage1` | 1 | wirft | `si_mk_still_image1` | 100, 107 |
| `SI_MkStillImage2` | 1 | wirft | `si_mk_still_image2` | 100 |
| `SI_ScoreByAvgClr` | 1 | wirft | `si_score_by_avg_clr` | 100 |
| `SI_ScoreByClrHstgr` | 1 | wirft | `si_score_by_clr_hstgr` | 100 |
| `SI_ScoreByFtrList` | 1 | wirft | `si_score_by_ftr_list` | 100, 107 |
| `SI_ScoreByPstnlClr` | 1 | wirft | `si_score_by_pstnl_clr` | 100 |
| `SI_ScoreByTexture` | 1 | wirft | `si_score_by_texture` | 100 |
| `SI_SetAvgClrFtr` | 1 | wirft | `si_set_avg_clr_ftr` | 100 |
| `SI_SetClrHstgrFtr` | 1 | wirft | `si_set_clr_hstgr_ftr` | 107 |
| `SI_SetPstnlClrFtr` | 1 | wirft | `si_set_pstnl_clr_ftr` | 107 |
| `SI_SetTextureFtr` | 1 | wirft | `si_set_texture_ftr` | 100, 107 |

## Neu in ORDX

Namen ohne Gegenst&uuml;ck in Oracle Multimedia.

| `ORDX_AUDIO` | Fassungen | Testteile |
|---|---:|---|
| `aus_blob` | 1 | 94, 95 |
| `check_properties_nr` | 1 | 94 |
| `pruefen` | 1 | 94 |

| `ORDX_DOC` | Fassungen | Testteile |
|---|---:|---|
| `aus_blob` | 1 | 95 |
| `pruefen` | 1 | 94 |

| `ORDX_FEHLER` | Fassungen | Testteile |
|---|---:|---|
| `aufruf` | 1 | 107 |
| `ausloesen` | 1 | 107 |
| `pruefen` | 1 | 92, 100 |
| `status` | 1 | 93, 94, 102, 104, 107 |

| `ORDX_FORMAT` | Fassungen | Testteile |
|---|---:|---|
| `aehnlichkeit` | 1 | 105 |
| `analysieren` | 6 | 92, 96, 98, 99, 102, 104, 105 |
| `bearbeiten` | 3 | 98, 105 |
| `befehl_pruefen` | 1 | 98 |
| `eigenschaften` | 1 | 107 |
| `einzelbild` | 1 | 100 |
| `erkennen` | 3 | 92 |
| `letztes_ergebnis` | 1 | 92, 93, 94, 102 |
| `merkmale` | 3 | 105 |
| `metadaten` | 3 | 102 |
| `pruefen` | 1 | 92 |
| `textauszug` | 3 | 104 |
| `wasserzeichen` | 3 | 98 |
| `wasserzeichen_bild` | 4 | 98 |
| `wert` | 1 | 102, 104, 105 |
| `xmp_schreiben` | 3 | 107 |

| `ORDX_IMAGE` | Fassungen | Testteile |
|---|---:|---|
| `aus_blob` | 1 | 93, 94, 95, 102 |
| `befehl` | 1 | 98 |
| `check_properties_nr` | 1 | 93 |
| `pruefen` | 1 | 93, 94 |

| `ORDX_INFO` | Fassungen | Testteile |
|---|---:|---|
| `engine_version` | 1 | 92, 95, 98, 100, 102, 104, 105 |
| `jdk_version` | 1 | 91 |
| `kanten` | 1 | 107 |
| `objekte` | 1 | 107 |
| `ordsys_methoden_aktiv` | 1 | 91 |
| `stufe` | 1 | 91, 92 |
| `teilstufe` | 1 | 92, 95, 98, 100, 102, 104, 105, 106 |
| `version` | 1 | 91, 92, 95, 98, 100, 102, 104, 105 |

| `ORDX_MODERN` | Fassungen | Testteile |
|---|---:|---|
| `aehnlichkeit` | 1 | 105 |
| `analysieren` | 1 | 105 |
| `bearbeiten` | 1 | 105 |
| `exif_json` | 1 | 107 |
| `iptc_json` | 1 | 107 |
| `medium_json` | 1 | 107 |
| `merkmale` | 1 | 105 |
| `metadaten` | 1 | 105, 107 |
| `pruefsumme` | 1 | 105 |
| `textauszug` | 1 | 105 |
| `version` | 1 | 105 |
| `xmp_json` | 1 | 107 |

| `ORDX_SI` | Fassungen | Testteile |
|---|---:|---|
| `merkmalsbild` | 3 | 100 |
| `merkmalstext` | 1 | 100 |
| `si_average_color` | 2 | 100 |
| `si_color_histogram` | 3 | 100 |
| `si_feature_list` | 1 | 100 |
| `si_positional_color` | 1 | 100 |
| `si_retain_features_nr` | 1 | 100 |
| `si_still_image` | 3 | 100 |
| `si_texture` | 1 | 100 |
| `vergleichen` | 1 | 100 |

| `ORDX_SOURCE` | Fassungen | Testteile |
|---|---:|---|
| `aus_blob` | 1 | 92, 94, 95, 96, 99, 107 |
| `get_content_in_lob` | 1 | 107 |
| `init` | 2 | 92, 95, 107 |
| `pruefsumme` | 2 | 92, 94, 95, 96, 99, 102, 104, 107 |
| `quellart` | 1 | 92 |

| `ORDX_VIDEO` | Fassungen | Testteile |
|---|---:|---|
| `aus_blob` | 1 | 94, 95, 107 |
| `check_properties_nr` | 1 | 94 |
| `einzelbild` | 2 | 94 |
| `pruefen` | 1 | 94 |
