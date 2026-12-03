
const multer = require("multer");
const path = require("path");
const crypto = require("crypto");
const fs = require("fs");

const TEMP_DIR = path.resolve(
    __dirname,
    "../../upload-temp"
);

const MAX_FILE_SIZE = 50 * 1024 * 1024;

// Tao thu muc tam neu chua ton tai
fs.mkdirSync(TEMP_DIR, {
    recursive: true,
    mode: 0o700
});

// Cau hinh luu tru file tam
const storage = multer.diskStorage({
    destination: (req, file, cb) => {
        cb(null, TEMP_DIR);
    },

    filename: (req, file, cb) => {
        const uniqueName =
            crypto.randomUUID() + ".epub";

        cb(null, uniqueName);
    }
});

// Kiem tra phan mo rong cua file
const fileFilter = (req, file, cb) => {
    const extension = path
        .extname(file.originalname)
        .toLowerCase();

    if (extension !== ".epub") {
        return cb(
            new Error("Chi chap nhan file EPUB.")
        );
    }

    cb(null, true);
};

// Cau hinh Multer
const upload = multer({
    storage: storage,
    fileFilter: fileFilter,

    limits: {
        fileSize: MAX_FILE_SIZE,
        files: 1,
        fields: 0,
        parts: 2
    }
});

// Middleware upload EPUB
const uploadEpub = (req, res, next) => {
    upload.single("epub")(req, res, (error) => {

        if (error instanceof multer.MulterError) {

            if (error.code === "LIMIT_FILE_SIZE") {
                return res.status(413).json({
                    success: false,
                    message: "File EPUB khong duoc vuot qua 50 MB."
                });
            }

            return res.status(400).json({
                success: false,
                message: "Du lieu upload khong hop le."
            });
        }

        if (error) {
            if (error.message === "Chi chap nhan file EPUB.") {
                return res.status(400).json({
                    success: false,
                    message: error.message
                });
            }

            console.error("Loi upload EPUB:", error.message);

            return res.status(500).json({
                success: false,
                message: "Khong the luu file EPUB."
            });
        }

        if (!req.file) {
            return res.status(400).json({
                success: false,
                message: "Vui long chon file EPUB."
            });
        }

        next();
    });
};

module.exports = {
    uploadEpub
};
