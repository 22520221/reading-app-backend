
const fs = require("fs/promises");

const {
    uploadBookEpub
} = require("../services/epubUploadService");

// POST /api/books/:id/epub
const uploadEpubFile = async (req, res) => {
    try {
        const bookId = Number(req.params.id);

        // Kiem tra BookID
        if (
            !Number.isInteger(bookId) ||
            bookId <= 0 ||
            bookId > 2147483647
        ) {
            return res.status(400).json({
                success: false,
                message: "BookID khong hop le."
            });
        }

        // Kiem tra file upload
        if (!req.file) {
            return res.status(400).json({
                success: false,
                message: "Vui long chon file EPUB."
            });
        }

        // Goi Service xu ly file
        const book = await uploadBookEpub(
            bookId,
            req.file
        );

        return res.status(200).json({
            success: true,
            message: "Upload EPUB thanh cong!",
            data: book
        });

    } catch (error) {
        console.error(
            "Loi uploadEpubFile:",
            error.message
        );

        const statusCode =
            [400, 404, 413].includes(error.statusCode)
                ? error.statusCode
                : 500;

        return res.status(statusCode).json({
            success: false,
            message: statusCode === 500
                ? "Loi khi upload file EPUB."
                : error.message
        });

    } finally {
        // Don file tam neu Controller tu choi request
        if (req.file?.path) {
            try {
                await fs.unlink(req.file.path);
            } catch (error) {
                if (error.code !== "ENOENT") {
                    console.error(
                        "Loi xoa file tam:",
                        error.message
                    );
                }
            }
        }
    }
};

module.exports = {
    uploadEpubFile
};
