const express = require("express");
const router = express.Router();

const {
    getAllBooks,
    getBookById,
    getRecentBooks,
    getMostReadBooks,
    createBook,
    updateBook,
    deleteBook
} = require("../controllers/bookController");

const {
    authenticateToken,
    authorizeRoles
} = require("../middlewares/authMiddleware");

const {
    uploadEpubFile
} = require("../controllers/epubUploadController");

const {
    uploadEpub
} = require("../middlewares/epubUploadMiddleware");
// ADMIN va USER: xem danh sach sach
router.get(
    "/",
    authenticateToken,
    authorizeRoles("admin", "user"),
    getAllBooks
);

// ADMIN va USER: xem sach moi trong 30 ngay
router.get(
    "/recent",
    authenticateToken,
    authorizeRoles("admin", "user"),
    getRecentBooks
);

// ADMIN va USER: xem sach duoc doc nhieu nhat
router.get(
    "/most-read",
    authenticateToken,
    authorizeRoles("admin", "user"),
    getMostReadBooks
);

// ADMIN va USER: xem chi tiet sach
router.get(
    "/:id",
    authenticateToken,
    authorizeRoles("admin", "user"),
    getBookById
);

// CHI ADMIN: them sach
router.post(
    "/",
    authenticateToken,
    authorizeRoles("admin"),
    createBook
);

// CHI ADMIN: cap nhat sach
router.put(
    "/:id",
    authenticateToken,
    authorizeRoles("admin"),
    updateBook
);

// CHI ADMIN: xoa sach
router.delete(
    "/:id",
    authenticateToken,
    authorizeRoles("admin"),
    deleteBook
);
// CHI ADMIN: upload hoac thay the EPUB
router.post(
    "/:id/epub",
    authenticateToken,
    authorizeRoles("admin"),
    uploadEpub,
    uploadEpubFile
);

module.exports = router;
