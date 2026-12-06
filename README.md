# Reading App – Backend API

Backend cho ứng dụng đọc sách điện tử của nhóm 12, cung cấp REST API cho ứng dụng Android và Web Admin.

## 1. Công nghệ sử dụng

- Node.js và Express.js
- Microsoft SQL Server (MSSQL)
- JWT: xác thực và phân quyền
- bcryptjs: mã hóa băm mật khẩu
- Multer và AdmZip: tiếp nhận và kiểm tra file EPUB
- Lưu trữ EPUB trên hệ thống file của server, không yêu cầu Supabase

## 2. Yêu cầu môi trường

- Node.js 22 trở lên (dự án đã sử dụng Node.js 22 và 24).
- npm và Git.
- SQL Server 2022 hoặc SQL Server Express tương thích.
- SQL Server Management Studio (SSMS) để quản lý database trên Windows (khuyến nghị).
- Postman hoặc curl để kiểm thử API (tùy chọn).

## 3. Cài đặt Backend trên máy cá nhân

### Bước 1. Clone repository

```bash
git clone https://github.com/22520221/reading-app-backend.git
cd reading-app-backend
```

### Bước 2. Cài đặt dependencies

```bash
npm ci
```

Nếu cần cập nhật dependencies theo `package.json`, sử dụng `npm install`.

### Bước 3. Chuẩn bị SQL Server

1. Khởi động dịch vụ SQL Server.
2. Bật TCP/IP trong SQL Server Configuration Manager.
3. Cấu hình TCP port cố định, ví dụ `1433`. Nếu dùng SQLEXPRESS, kiểm tra cấu hình TCP Dynamic Ports và TCP Port tại IPAll; khởi động lại dịch vụ SQL Server sau khi thay đổi.
4. Sử dụng SQL Server Authentication (bật Mixed Mode nếu cần) và tài khoản SQL có quyền truy cập database.
5. Khôi phục database `ReadingAppDB` từ bản sao được nhóm cung cấp hoặc chạy script SQL khởi tạo schema chính thức của nhóm.

Các bảng chính:

| Bảng | Chức năng |
| --- | --- |
| Users | Tài khoản, mật khẩu đã băm, vai trò và trạng thái |
| Categories | Danh mục sách |
| Books | Thông tin sách, đường dẫn EPUB và ảnh bìa |
| ReadingHistory | Vị trí, phần trăm và thời gian đọc gần nhất của người dùng |

`ReadingHistory` liên kết với `Users` và `Books`, mỗi cặp người dùng – sách có tối đa một bản ghi lịch sử.

**Lưu ý:** Chỉ tạo database rỗng không đủ để chạy các API nghiệp vụ. Cần schema đầy đủ, khóa ngoại, ràng buộc và tài khoản thử nghiệm. Nếu repository chưa có script SQL hoặc bản sao database, liên hệ nhóm để nhận dữ liệu khởi tạo phù hợp. Không sử dụng dữ liệu cá nhân hoặc mật khẩu thật trong dữ liệu demo.

### Bước 4. Cấu hình biến môi trường

Tạo file `.env` tại thư mục gốc của Backend (cùng cấp với `package.json`). Nếu có `.env.example`, có thể sao chép file đó trước khi chỉnh sửa.

```dotenv
PORT=3000
DB_SERVER=localhost
DB_PORT=1433
DB_NAME=ReadingAppDB
DB_USER=reading_app_user
DB_PASSWORD=your_database_password
JWT_SECRET=replace_with_a_random_secret
JWT_EXPIRES_IN=1h
```

Thay các giá trị mẫu bằng thông tin thực tế. Tài khoản SQL mẫu phải được tạo và cấp quyền trước khi sử dụng. Có thể tạo JWT secret ngẫu nhiên bằng lệnh:

```bash
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

Backend kết nối MSSQL qua host và port; không chỉ định riêng `DB_INSTANCE=SQLEXPRESS` thay cho port. Nếu SQL Server sử dụng port khác, sửa `DB_PORT` tương ứng. Kiểm tra tên biến thời hạn JWT theo cấu hình xác thực trong source nếu cần tùy chỉnh.

Không commit `.env`, mật khẩu, JWT secret hoặc token đăng nhập.

### Bước 5. Chuẩn bị thư mục EPUB

Tạo thư mục `uploads` tại thư mục gốc Backend nếu chưa tồn tại:

Windows CMD:

```cmd
if not exist uploads mkdir uploads
```

Linux:

```bash
mkdir -p uploads
```

File EPUB được lưu trên server. Nếu khôi phục database có sách sẵn, cần sao chép các file EPUB tương ứng để khớp với `Books.EpubStoragePath`, ví dụ `uploads/example.epub`. Không cần tài khoản Supabase.

### Bước 6. Khởi động Backend

Chế độ phát triển:

```bash
npm run dev
```

Backend mặc định được truy cập tại:

```text
http://localhost:3000/api
```

## 4. Kiểm tra kết nối

```bash
curl http://localhost:3000/api/health
curl http://localhost:3000/api/health/db
```

API health kiểm tra Backend; API health/db kiểm tra kết nối database. Kiểm tra nội dung phản hồi để xác nhận thành công trước khi thử API nghiệp vụ.

## 5. Danh sách API chính

Tất cả đường dẫn dưới đây có tiền tố `/api`.

| Method | Endpoint | Chức năng |
| --- | --- | --- |
| POST | /auth/login | Đăng nhập |
| GET | /auth/me | Thông tin tài khoản hiện tại |
| GET | /categories | Danh sách danh mục |
| POST | /categories | Tạo danh mục |
| PUT, DELETE | /categories/:id | Sửa, xóa danh mục |
| GET | /books | Danh sách, tìm kiếm và lọc sách |
| GET | /books/recent | Sách mới |
| GET | /books/most-read | Sách được nhiều người đọc |
| POST | /books | Tạo sách |
| PUT, DELETE | /books/:id | Sửa, xóa sách |
| POST | /books/:id/epub | Upload EPUB (Admin) |
| GET | /books/:id/download | Tải EPUB |
| GET | /books/:id/chapters | Danh sách chương |
| GET | /books/:id/chapters/:chapterNumber | Nội dung chương |
| GET, POST | /users | Danh sách, tạo người dùng (Admin) |
| GET, PUT, DELETE | /users/:id | Xem, sửa, xóa người dùng theo quyền |
| GET, POST | /reading-history | Danh sách, tạo lịch sử đọc |
| GET, PUT, DELETE | /reading-history/:id | Xem, cập nhật, xóa lịch sử theo quyền |

Ví dụ tìm kiếm sách: `GET /api/books?keyword=Hyouka&categoryId=1`. Có thể lọc thêm bằng `author`.

### Xác thực

Gửi `POST /api/auth/login` với header `Content-Type: application/json` và body:

```json
{
  "Email": "user@example.com",
  "Password": "your_password"
}
```

Sử dụng token nhận được trong header của các API yêu cầu đăng nhập:

```http
Authorization: Bearer YOUR_JWT_TOKEN
```

### Phân quyền

| Chức năng | Admin | User |
| --- | --- | --- |
| Sách và danh mục | Xem, thêm, sửa, xóa | Xem |
| Quản lý người dùng | CRUD | Xem và sửa tài khoản của mình trong phạm vi cho phép |
| Lịch sử đọc | CRUD toàn bộ | CRUD lịch sử của mình |
| Upload EPUB qua API quản trị | Có | Không |

Các API tải EPUB và đọc chương hiện được cung cấp công khai.

### Upload EPUB

Sử dụng `POST /api/books/:id/epub` với token Admin, body `multipart/form-data`, trường file tên `epub`. Sách phải tồn tại trước khi upload. Backend cập nhật thông tin lưu trữ trong database. Giới hạn upload của reverse proxy có thể thấp hơn giới hạn Backend.

### Đồng bộ lịch sử đọc

Android sử dụng `GET /api/reading-history` để tìm bản ghi hiện có, `POST /api/reading-history` để tạo mới hoặc `PUT /api/reading-history/:id` để cập nhật theo HistoryID.

Ví dụ body tạo lịch sử đọc của User:

```json
{
  "BookID": 25,
  "LastReadPosition": 350,
  "ProgressPercent": 35.0
}
```

UserID được xác định từ JWT đối với tài khoản User. BookID phải tồn tại; vị trí đọc là số nguyên không âm và tiến độ nằm trong khoảng 0–100. Khi cập nhật, sử dụng HistoryID của bản ghi thay vì BookID trong URL.

## 6. Kết nối Android và Web Admin

| Môi trường | Base URL ví dụ |
| --- | --- |
| Máy chạy Backend | `http://localhost:3000/api/` |
| Android Emulator chuẩn của Android Studio | `http://10.0.2.2:3000/api/` |
| Thiết bị thật hoặc giả lập khác | `http://IP_MAY_CHAY_BACKEND:3000/api/` |
| VPS | `http://IP_HOAC_DOMAIN_VPS/api/` (nếu có reverse proxy) |

Android cấu hình Base URL trong `ApiClient.java`. Web Admin cấu hình `VITE_API_BASE_URL` phù hợp hoặc dùng `/api` khi triển khai cùng reverse proxy. Thiết bị cần truy cập được server qua mạng. HTTP chỉ nên dùng trong môi trường phát triển/demo; triển khai thực tế nên dùng HTTPS.

## 7. Triển khai trên VPS (tham khảo)

Môi trường của nhóm sử dụng Ubuntu, SQL Server trong Docker, PM2 và Nginx. Sau khi chuẩn bị database, `.env`, dependencies và thư mục EPUB như trên, có thể chạy Backend bằng PM2:

```bash
npm install -g pm2
pm2 start npm --name reading-backend -- run dev
pm2 status
pm2 save
```

Đây là ví dụ chạy cho môi trường demo mới; với VPS đang hoạt động, giữ nguyên tiến trình PM2 và cấu hình hiện có. Khi triển khai lâu dài, ưu tiên script khởi động production nếu repository cung cấp.

Nginx có thể chuyển tiếp `/api/` đến Backend tại `http://localhost:3000` và phục vụ Web Admin. Cần cấu hình HTTPS, giới hạn upload phù hợp và không công khai cổng database nếu không cần thiết.

## 8. Xử lý lỗi thường gặp

| Lỗi | Cách kiểm tra |
| --- | --- |
| Cannot find module | Chạy `npm ci` hoặc `npm install` |
| MSSQL connection failed | Kiểm tra dịch vụ SQL Server, TCP/IP, port, tài khoản và `.env` |
| Invalid object name | Kiểm tra database và schema đã được khởi tạo |
| HTTP 401 | Đăng nhập lại, kiểm tra JWT và header Authorization |
| HTTP 403 | Kiểm tra vai trò và quyền sở hữu dữ liệu |
| HTTP 404 khi tải EPUB | Kiểm tra BookID, EpubStoragePath và file trong uploads |
| HTTP 409 khi tạo lịch sử | Tìm HistoryID hiện có và dùng PUT |
| HTTP 413 khi upload | Kiểm tra giới hạn dung lượng Backend và reverse proxy |
| Android không kết nối | Kiểm tra Base URL, mạng, firewall và health API |

## 9. Quản lý source code

Không đưa các nội dung sau lên GitHub: `.env` chứa thông tin thật, `node_modules/`, file EPUB và dữ liệu upload cá nhân, database backup, token và log nhạy cảm. Các thành viên nên kiểm tra `git status` trước khi commit và chỉ thêm những file liên quan đến chức năng đang phát triển.

Repository: https://github.com/22520221/reading-app-backend
