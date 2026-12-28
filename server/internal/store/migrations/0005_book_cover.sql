-- Whether a cover image is stored for the book (books/<id>.cover). Covers of
-- PDFs are drawn by the client from the first page and uploaded.
ALTER TABLE books ADD COLUMN has_cover INTEGER NOT NULL DEFAULT 0;
