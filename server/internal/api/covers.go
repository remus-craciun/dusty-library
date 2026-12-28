package api

import (
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
)

// maxCoverBytes caps an uploaded cover. Clients send a small thumbnail.
const maxCoverBytes = 2 << 20

// coverContentTypes are the image types accepted as covers, as detected from
// the content.
var coverContentTypes = map[string]bool{
	"image/png":  true,
	"image/jpeg": true,
	"image/webp": true,
}

// coverPath is where the cover image of a book is kept. The type is detected
// from the content when it is served.
func (s *Server) coverPath(id int64) string {
	return filepath.Join(s.booksDir, fmt.Sprintf("%d.cover", id))
}

// handlePutCover stores a cover image for a book (the request body is the
// image) and returns the updated book.
func (s *Server) handlePutCover(w http.ResponseWriter, r *http.Request) {
	id, ok := pathID(r)
	if !ok {
		writeError(w, http.StatusBadRequest, "invalid id")
		return
	}
	uid := mustUser(r)
	if _, err := s.store.BookByID(r.Context(), uid, id); err != nil {
		s.fail(w, err)
		return
	}
	raw, err := io.ReadAll(http.MaxBytesReader(w, r.Body, maxCoverBytes))
	if err != nil {
		var tooBig *http.MaxBytesError
		if errors.As(err, &tooBig) {
			writeError(w, http.StatusRequestEntityTooLarge, "cover too large")
			return
		}
		writeError(w, http.StatusBadRequest, "could not read cover")
		return
	}
	if !coverContentTypes[http.DetectContentType(raw)] {
		writeError(w, http.StatusUnsupportedMediaType, "cover must be a PNG, JPEG or WebP image")
		return
	}
	if err := os.MkdirAll(s.booksDir, 0o755); err != nil {
		s.fail(w, err)
		return
	}
	tmp := s.coverPath(id) + ".tmp"
	if err := os.WriteFile(tmp, raw, 0o644); err != nil {
		s.fail(w, err)
		return
	}
	if err := os.Rename(tmp, s.coverPath(id)); err != nil {
		os.Remove(tmp)
		s.fail(w, err)
		return
	}
	b, err := s.store.SetBookCover(r.Context(), uid, id, true)
	if err != nil {
		s.fail(w, err)
		return
	}
	writeJSON(w, http.StatusOK, b)
}

// handleGetCover serves the stored cover image of a book.
func (s *Server) handleGetCover(w http.ResponseWriter, r *http.Request) {
	id, ok := pathID(r)
	if !ok {
		writeError(w, http.StatusBadRequest, "invalid id")
		return
	}
	if _, err := s.store.BookByID(r.Context(), mustUser(r), id); err != nil {
		s.fail(w, err)
		return
	}
	raw, err := os.ReadFile(s.coverPath(id))
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			writeError(w, http.StatusNotFound, "no cover")
			return
		}
		s.fail(w, err)
		return
	}
	w.Header().Set("Content-Type", http.DetectContentType(raw))
	w.Header().Set("Cache-Control", "private, max-age=86400")
	w.Write(raw)
}
