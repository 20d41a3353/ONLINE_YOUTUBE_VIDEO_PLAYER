# syntax=docker/dockerfile:1
FROM python:3.12-slim AS downloader

RUN apt-get update \
    && apt-get install -y --no-install-recommends ffmpeg ca-certificates \
    && pip install --no-cache-dir -U yt-dlp \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /downloads
COPY links.txt /downloads/links.txt

# Mount YOUTUBE_COOKIES securely at build time (not saved in image layers)
RUN --mount=type=secret,id=yt_cookies \
    set -eu; \
    mkdir -p /out/videos; \
    while IFS= read -r url || [ -n "$url" ]; do \
      url="$(echo "$url" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"; \
      [ -z "$url" ] && continue; \
      case "$url" in \#*) continue ;; esac; \
      yt-dlp \
        --cookies /run/secrets/yt_cookies \
        --no-playlist \
        --no-abort-on-error \
        --remote-components ejs:github \
        -f "bv*[vcodec^=avc1][ext=mp4]+ba[acodec^=mp4a]/b[ext=mp4]/bv*+ba/b" \
        --merge-output-format mp4 \
        -o "/out/videos/%(id)s.%(ext)s" \
        "$url" || echo "WARN: failed $url"; \
    done < /downloads/links.txt

FROM nginx:alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY index.html /usr/share/nginx/html/index.html
COPY --from=downloader /out/videos/ /usr/share/nginx/html/videos/

EXPOSE 80











# FROM nginx:alpine

# COPY videos/ /usr/share/nginx/html/videos/

# RUN cat <<'EOF' > /usr/share/nginx/html/index.html
# <!DOCTYPE html>
# <html lang="en">
# <head>
#     <meta charset="UTF-8">
#     <meta name="viewport" content="width=device-width, initial-scale=1">
#     <title>Offline Video Player</title>

#     <style>
#         * { box-sizing: border-box; }

#         body {
#             margin: 0;
#             background: #0f0f0f;
#             color: white;
#             font-family: Arial, sans-serif;
#         }

#         header {
#             background: #202020;
#             padding: 20px;
#             font-size: 24px;
#             font-weight: bold;
#         }

#         .container {
#             display: flex;
#             min-height: 85vh;
#         }

#         .sidebar {
#             width: 320px;
#             background: #181818;
#             padding: 15px;
#             overflow-y: auto;
#         }

#         .main {
#             flex: 1;
#             min-width: 0;
#             padding: 20px;
#             text-align: center;
#         }

#         video {
#             width: 100%;
#             max-height: 75vh;
#             background: black;
#             border-radius: 10px;
#         }

#         .video-item {
#             padding: 14px;
#             margin-bottom: 8px;
#             background: #282828;
#             border-radius: 8px;
#             cursor: pointer;
#             overflow-wrap: anywhere;
#         }

#         .video-item:hover,
#         .video-item.active {
#             background: #2563eb;
#         }

#         input, select, button {
#             padding: 10px;
#             margin: 5px;
#             border: none;
#             border-radius: 6px;
#         }

#         input {
#             width: 95%;
#         }

#         button {
#             background: #2563eb;
#             color: white;
#             cursor: pointer;
#         }

#         @media (max-width: 700px) {
#             .container { flex-direction: column-reverse; }
#             .sidebar { width: 100%; }
#         }
#     </style>
# </head>

# <body>

# <header>Offline Video Player</header>

# <div class="container">

#     <div class="sidebar">

#         <input
#             id="search"
#             placeholder="Search videos..."
#             oninput="renderVideos()"
#         >

#         <h3>Video Library</h3>

#         <div id="videoList"></div>

#     </div>

#     <div class="main">

#         <h2 id="title">Select a video</h2>

#         <video id="player" controls playsinline></video>

#         <div>
#             <button onclick="previousVideo()">Previous</button>

#             <button onclick="player.currentTime = Math.max(0, player.currentTime - 10)">
#                 -10s
#             </button>

#             <button onclick="player.currentTime += 10">
#                 +10s
#             </button>

#             <button onclick="nextVideo()">Next</button>

#             <select onchange="player.playbackRate = Number(this.value)">
#                 <option value="0.5">0.5x</option>
#                 <option value="1" selected>1x</option>
#                 <option value="1.25">1.25x</option>
#                 <option value="1.5">1.5x</option>
#                 <option value="2">2x</option>
#             </select>
#         </div>

#     </div>

# </div>

# <script>
#     const player = document.getElementById("player");

#     let videos = [];
#     let currentIndex = -1;

#     async function loadVideos() {
#         try {
#             const response = await fetch("/videos/manifest.json");

#             if (!response.ok) {
#                 throw new Error("Unable to load video library");
#             }

#             videos = await response.json();

#             renderVideos();

#             if (videos.length > 0) {
#                 playVideo(0, false);
#             }
#         } catch (error) {
#             document.getElementById("title").textContent = error.message;
#         }
#     }

#     function renderVideos() {
#         const search = document.getElementById("search").value.toLowerCase();
#         const list = document.getElementById("videoList");

#         list.replaceChildren();

#         videos.forEach((video, index) => {

#             if (!video.title.toLowerCase().includes(search)) {
#                 return;
#             }

#             const item = document.createElement("div");

#             item.className = "video-item";

#             if (index === currentIndex) {
#                 item.classList.add("active");
#             }

#             item.textContent = `${index + 1}. ${video.title}`;

#             item.onclick = () => playVideo(index);

#             list.appendChild(item);
#         });
#     }

#     function playVideo(index, autoplay = true) {
#         if (index < 0 || index >= videos.length) {
#             return;
#         }

#         currentIndex = index;

#         const video = videos[index];

#         player.src = "/videos/" + encodeURIComponent(video.file);

#         document.getElementById("title").textContent = video.title;

#         renderVideos();

#         if (autoplay) {
#             player.play().catch(console.error);
#         }
#     }

#     function nextVideo() {
#         playVideo(currentIndex + 1);
#     }

#     function previousVideo() {
#         playVideo(currentIndex - 1);
#     }

#     player.addEventListener("ended", nextVideo);

#     loadVideos();
# </script>

# </body>
# </html>
# EOF

# EXPOSE 80

# CMD ["nginx", "-g", "daemon off;"]
