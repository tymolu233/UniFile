# 1.0 WebDAV 使用自研 URLSession 适配器

FilesProvider 上游停在 2019，1.0 不依赖它。WebDAV 用 `URLSession` 按 RFC 4918 实现列举、读写与 Range 读取。
