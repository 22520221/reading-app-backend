
const fs = require("fs/promises");
const path = require("path");
const AdmZip = require("adm-zip");

const {
    sql,
    pool,
    poolConnect
} = require("../config/database");

const UPLOAD_DIR = path.resolve(
    __dirname,
    "../../uploads"
);

// Tao loi kem HTTP status
function createError(message, statusCode) {
    const error = new Error(message);
    error.statusCode = statusCode;
    return error;
}

// Xoa file an toan
async function removeFile(filePath) {
    if (!filePath) return;

    try {
        await fs.unlink(filePath);
    } catch (error) {
        if (error.code !== "ENOENT") {
            console.error(
                "Loi don dep file:",
                error.message
            );
        }
    }
}

// Kiem tra cau truc EPUB
function validateEpub(filePath) {
    try {
        const zip = new AdmZip(filePath);

        const mimeEntry = zip.getEntry("mimetype");

        const containerEntry = zip.getEntry(
            "META-INF/container.xml"
        );

        if (!mimeEntry || !containerEntry) {
            throw new Error("Thieu thanh phan EPUB.");
        }

        // Gioi han kich thuoc metadata truoc khi doc
        if (
            mimeEntry.header.size > 100 ||
            containerEntry.header.size > 1024 * 1024
        ) {
            throw new Error("Metadata qua lon.");
        }

        const mimeType = mimeEntry
            .getData()
            .toString("utf8")
            .trim();

        if (mimeType !== "application/epub+zip") {
            throw new Error("Mimetype khong hop le.");
        }

        const containerXml = containerEntry
            .getData()
            .toString("utf8");

        if (!containerXml.includes("rootfile")) {
            throw new Error("Container khong hop le.");
        }

        // Kiem tra co file OPF
        const hasOpf = zip.getEntries().some(
            (entry) =>
                !entry.isDirectory &&
                entry.entryName.toLowerCase()
                    .endsWith(".opf")
        );

        if (!hasOpf) {
            throw new Error("Khong tim thay file OPF.");
        }

    } catch (error) {
        throw createError(
            "File khong co cau truc EPUB hop le.",
            400
        );
    }
}

// Upload hoac thay the EPUB
async function uploadBookEpub(bookId, file) {
    const tempPath = file.path;

    let finalPath = null;
    let databaseWriteStarted = false;

    try {
        await poolConnect;

        // Kiem tra sach ton tai
        const bookResult = await pool.request()
            .input("BookID", sql.Int, bookId)
            .query(`
                SELECT
                    BookID,
                    Title,
                    EpubStoragePath
                FROM dbo.Books
                WHERE BookID = @BookID
            `);

        const book = bookResult.recordset[0];

        if (!book) {
            throw createError(
                "Khong tim thay sach.",
                404
            );
        }

        // Kiem tra cau truc file
        validateEpub(tempPath);

        // Dam bao thu muc uploads ton tai
        await fs.mkdir(UPLOAD_DIR, {
            recursive: true
        });

        const filename = path.basename(file.filename);

        const storagePath = `uploads/${filename}`;

        finalPath = path.join(
            UPLOAD_DIR,
            filename
        );

        // Chuyen file tam sang thu muc chinh
        await fs.rename(tempPath, finalPath);

        // Cap nhat thong tin EPUB trong SQL Server
        databaseWriteStarted = true;

        const result = await pool.request()
            .input("BookID", sql.Int, bookId)
            .input(
                "EpubStoragePath",
                sql.NVarChar(sql.MAX),
                storagePath
            )
            .input(
                "EpubOriginalName",
                sql.NVarChar(sql.MAX),
                file.originalname
            )
            .input(
                "EpubSizeBytes",
                sql.BigInt,
                file.size
            )
            .query(`
                UPDATE dbo.Books
                SET
                    EpubStoragePath = @EpubStoragePath,
                    EpubOriginalName = @EpubOriginalName,
                    EpubSizeBytes = @EpubSizeBytes,
                    UpdatedAt = SYSDATETIME()
                OUTPUT
                    INSERTED.BookID,
                    INSERTED.Title,
                    INSERTED.EpubStoragePath,
                    INSERTED.EpubOriginalName,
                    INSERTED.EpubSizeBytes,
                    INSERTED.UpdatedAt
                WHERE BookID = @BookID
            `);

        const updatedBook = result.recordset[0];

        if (!updatedBook) {
            databaseWriteStarted = false;

            throw createError(
                "Khong tim thay sach de cap nhat.",
                404
            );
        }

        // Giu lai file EPUB cu de tranh mat du lieu
        console.log(
            "Upload EPUB thanh cong:",
            bookId,
            storagePath
        );

        return updatedBook;

    } catch (error) {

        // Don file moi neu chua ghi Database.
        // Neu ket qua ghi SQL khong chac chan,
        // giu file de tranh mat file da duoc tham chieu.
        if (finalPath && !databaseWriteStarted) {
            await removeFile(finalPath);
        }

        if (finalPath && databaseWriteStarted) {
            console.error(
                "Can doi soat file EPUB:",
                finalPath
            );
        }

        throw error;

    } finally {
        // Don file tam neu van con ton tai
        await removeFile(tempPath);
    }
}

module.exports = {
    uploadBookEpub
};
