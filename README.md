# Reading App – Backend API

Backend cho ứng dụng đọc sách điện tử của nhóm 12, cung cấp REST API cho Android và Web Admin. Hướng dẫn này cho phép dựng môi trường demo độc lập, không cần VPS hoặc Supabase của nhóm.

### Triển khai tự động trên VPS

Dự án cung cấp script `deploy.sh` giúp tự động hóa quá trình
cài đặt và triển khai hệ thống Reading App trên VPS Ubuntu.

#### Bước 1. Kết nối VPS thông qua SSH

```bash
ssh root@<VPS_IP>
```

#### Bước 2. Tải script triển khai từ GitHub

```bash
curl -fsSL https://raw.githubusercontent.com/22520221/reading-app-backend/main/deploy.sh -o ~/deploy.sh
```

#### Bước 3. Chạy script triển khai

```bash
sudo bash ~/deploy.sh
```

Thực hiện theo các yêu cầu cấu hình xuất hiện trong quá trình
chạy script và chờ quá trình triển khai hoàn tất.

Script hỗ trợ tự động hóa các công việc:

- Cài đặt các công cụ và môi trường cần thiết.
- Tải source code từ GitHub.
- Cài đặt Node.js, Docker, PM2 và Nginx.
- Khởi tạo SQL Server bằng Docker.
- Khởi tạo Database, bảng và dữ liệu mẫu.
- Cài đặt dependencies của Backend.
- Khởi động Backend bằng PM2.
- Build Web Admin.
- Cấu hình Nginx Reverse Proxy.

#### Bước 4. Kiểm tra sau khi triển khai

```bash
pm2 list
docker ps
systemctl status nginx --no-pager
```

Kiểm tra Backend API:

```bash
curl http://localhost:3000/api/health
curl http://localhost:3000/api/health/db
```

#### Đường dẫn triển khai mặc định

| Thành phần | Đường dẫn |
|---|---|
| Dự án | `/var/www/mobile-app-project` |
| Backend | `/var/www/mobile-app-project/backend` |
| Web Admin | `/var/www/mobile-app-project/admin-web` |
| File EPUB | `/var/www/mobile-app-project/backend/uploads` |
| Web Admin build | `/var/www/mobile-app-project/admin-web/dist` |

#### Truy cập hệ thống

- Web Admin: `http://<VPS_IP>/`
- Backend API: `http://<VPS_IP>/api`
- Health Check: `http://<VPS_IP>/api/health`
- Database Health Check: `http://<VPS_IP>/api/health/db`

> Lưu ý: Script được sử dụng để triển khai trên VPS mới.
> Không chạy lại tùy tiện trên VPS đang hoạt động vì có thể
> ảnh hưởng đến cấu hình và dịch vụ hiện tại.
> Nên kiểm tra nội dung script trước khi chạy với quyền root.

## 1. Công nghệ và chức năng

- Node.js, Express.js, Microsoft SQL Server.
- JWT xác thực và phân quyền Admin/User; bcryptjs băm mật khẩu.
- Multer, AdmZip, fast-xml-parser và Cheerio hỗ trợ xử lý EPUB.
- Quản lý sách, danh mục, người dùng, lịch sử đọc; tìm kiếm, lọc, sách mới và sách được đọc nhiều.
- Lưu EPUB trên hệ thống file của server, tải sách và đọc nội dung theo chương.

## 2. Yêu cầu môi trường

- Node.js 22 trở lên (nhóm sử dụng Node.js 22 và 24), npm, Git.
- SQL Server 2022 hoặc SQL Server 2022 Express; schema yêu cầu compatibility level 160.
- SQL Server Management Studio (SSMS) trên Windows.
- Postman hoặc curl để kiểm thử API; sqlcmd nếu muốn chạy SQL bằng dòng lệnh.

## 3. Cấu trúc thư mục

```text
reading-app-backend/
├── database/
│   ├── 01_create_database.sql
│   ├── 02_create_tables.sql
│   └── 03_seed_data.sql
├── sample-data/
│   ├── sample-novel.epub
│   ├── sample-science.epub
│   └── sample-reading.epub
├── src/
│   ├── config/database.js
│   ├── app.js
│   └── server.js
├── uploads/              # Tạo khi cài đặt, không commit
├── .env.example
├── .gitignore
├── package.json
├── package-lock.json
└── README.md
```

## 4. Tái tạo Backend từ đầu trên Windows

**Quan trọng:** Thực hiện trên môi trường demo mới, với SQL Server chưa có database `ReadingAppDB`. Không chạy bộ script trên database đang sử dụng hoặc VPS của nhóm. Script không xóa database cũ; nếu database đã tồn tại, dừng lại và chọn một SQL Server instance độc lập. Không ghi đè `.env` hoặc EPUB hiện có.

### Bước 1. Clone repository

```cmd
git clone https://github.com/22520221/reading-app-backend.git
cd reading-app-backend
```

### Bước 2. Cài đặt dependencies

```cmd
npm ci
```

Nếu lệnh thất bại vì package-lock.json không đồng bộ, kiểm tra lỗi trước khi dùng `npm install`. Lệnh `npm install` có thể thay đổi lockfile và phiên bản phụ thuộc.

### Bước 3. Cài đặt và cấu hình SQL Server

1. Cài SQL Server 2022 Express (hoặc SQL Server 2022) và SSMS. Khi cài Database Engine, chọn Mixed Mode nếu sử dụng SQL Server Authentication, đặt mật khẩu riêng cho `sa`.
2. Mở SQL Server Configuration Manager → SQL Server Network Configuration → Protocols for SQLEXPRESS (hoặc instance đã cài) → bật TCP/IP.
3. Mở Properties của TCP/IP → IP Addresses. Nếu Listen All = Yes, tại IPAll xóa giá trị TCP Dynamic Ports và đặt TCP Port = 1433. Nếu cổng đã được sử dụng, chọn cổng trống khác và cập nhật DB_PORT tương ứng. Nếu Listen All = No, cấu hình địa chỉ IP đang sử dụng tương ứng.
4. Khởi động lại dịch vụ SQL Server của instance vừa cấu hình. Nếu SQL Server đã cài nhưng chưa bật Mixed Mode, có thể bật trong SSMS → Server Properties → Security, sau đó khởi động lại dịch vụ; kiểm tra login `sa` đã được bật nếu dùng tài khoản này.
5. Mở SSMS, kết nối Database Engine với Server name `localhost,1433` (hoặc cổng đã chọn), SQL Server Authentication và tài khoản đã cấu hình. Có thể cần Trust server certificate trong môi trường demo local.
6. Kiểm tra kết nối TCP và database hiện có bằng New Query:

```sql
SELECT @@VERSION AS SqlServerVersion;
SELECT DB_ID(N'ReadingAppDB') AS ExistingDatabaseID;
```

Chỉ tiếp tục khi ExistingDatabaseID là NULL trên instance demo mới. Tài khoản `sa` chỉ dùng để đơn giản hóa demo local; môi trường thực tế nên dùng tài khoản riêng có quyền tối thiểu. Không mở cổng MSSQL ra Internet.

**Trường hợp SQL Server đã được cài đặt và đang hoạt động:**

Không bắt buộc thay đổi cổng SQL Server thành 1433. Có thể xác định cổng TCP hiện tại bằng truy vấn sau trong SSMS:

```sql
SELECT ip_address, port, type_desc, state_desc
FROM sys.dm_tcp_listener_states
WHERE type_desc = 'TSQL';
```

Sử dụng cổng TCP đang hoạt động để cấu hình DB_PORT trong file .env.

Ví dụ, trong môi trường kiểm thử của nhóm, SQL Server Express sử dụng cổng 65171 và Backend kết nối thành công mà không cần thay đổi cấu hình SQL Server.

### Bước 4. Tạo database và bảng

Trong SSMS, chọn File → Open → File, mở từng script dưới đây từ thư mục `database/`. Kiểm tra đúng kết nối demo, nhấn Execute và kiểm tra Messages trước khi chạy file tiếp theo.

1. `01_create_database.sql`: tạo ReadingAppDB với collation SQL_Latin1_General_CP1_CI_AS, compatibility level 160.
2. `02_create_tables.sql`: tạo 4 bảng, khóa chính, khóa ngoại, UNIQUE, CHECK và DEFAULT. Script yêu cầu database trống.

| Bảng | Chức năng |
| --- | --- |
| Users | Tài khoản, mật khẩu đã băm, vai trò, trạng thái |
| Categories | Danh mục sách |
| Books | Thông tin sách, metadata EPUB và ảnh bìa |
| ReadingHistory | Vị trí, phần trăm và thời gian đọc gần nhất |

Mỗi cặp UserID–BookID có tối đa một bản ghi lịch sử. Xóa danh mục đặt CategoryID của sách về NULL; xóa sách hoặc người dùng sẽ xóa lịch sử liên quan theo khóa ngoại.

### Bước 5. Chuẩn bị EPUB mẫu

Tại CMD, trong thư mục gốc Backend:

```cmd
if not exist uploads mkdir uploads
copy /-Y sample-data\*.epub uploads\
dir uploads
```

| Tên sách | File | Bytes |
| --- | --- | ---: |
| Chuyến hành trình đầu tiên | sample-novel.epub | 2572 |
| Khám phá thế giới khoa học | sample-science.epub | 2582 |
| Thói quen đọc sách | sample-reading.epub | 2544 |

Ba EPUB chứa nội dung demo tiếng Việt tự tạo, mỗi sách có 3 chương, không có ảnh bìa. Không thay đổi tên hoặc nội dung file nếu chưa cập nhật metadata trong seed.

### Bước 6. Khởi tạo dữ liệu mẫu

Mở `database/03_seed_data.sql` trong SSMS với encoding UTF-8, kiểm tra tiếng Việt hiển thị đúng rồi Execute. Script chỉ chạy trên bốn bảng trống, tạo dữ liệu trong transaction và rollback nếu xảy ra lỗi.

Kết quả mong đợi:

| TableName | Total |
| --- | ---: |
| Users | 2 |
| Categories | 3 |
| Books | 3 |
| ReadingHistory | 2 |

Kiểm tra thêm:

```sql
USE ReadingAppDB;
SELECT BookID, Title, EpubStoragePath, EpubOriginalName, EpubSizeBytes FROM dbo.Books;
SELECT UserID, FullName, Email, Role, IsActive FROM dbo.Users;
```

Các đường dẫn EPUB phải khớp với file trong uploads/. Ghi lại BookID thực tế để kiểm thử API.

Nếu sử dụng sqlcmd (tùy chọn thay cho SSMS), chạy lần lượt các lệnh sau trên instance demo mới; dừng ngay nếu có lỗi. Ví dụ với sqlcmd ODBC, cổng 1433, login sa (nhập mật khẩu khi được hỏi):

```cmd
sqlcmd -S localhost,1433 -U sa -C -b -f 65001 -i database\01_create_database.sql
sqlcmd -S localhost,1433 -U sa -C -b -f 65001 -i database\02_create_tables.sql
sqlcmd -S localhost,1433 -U sa -C -b -f 65001 -i database\03_seed_data.sql
```

Sao chép EPUB theo bước 5 trước khi chạy seed. `-b` trả mã lỗi khi SQL thất bại; `-f 65001` đọc UTF-8. Không chạy lại các script trên database đã có dữ liệu.

### Bước 7. Cấu hình biến môi trường

Chỉ trên repository mới chưa có `.env`:

```cmd
copy /-Y .env.example .env
notepad .env
```

```dotenv
PORT=3000
DB_SERVER=localhost
DB_PORT=1433
DB_NAME=ReadingAppDB
DB_USER=sa
DB_PASSWORD=your_sql_server_password
JWT_SECRET=replace_with_your_random_secret
JWT_EXPIRES_IN=1h
```

Thay mật khẩu SQL và JWT secret bằng giá trị riêng. Nếu dùng tài khoản SQL khác, tài khoản phải được tạo và cấp quyền truy cập database trước. Tạo JWT secret ngẫu nhiên bằng:

```cmd
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

Backend kết nối qua host và port, không sử dụng DB_INSTANCE. Không commit `.env` hoặc chia sẻ secret/token thật.

### Bước 8. Khởi động Backend

```cmd
npm start
```

Hoặc dùng `npm run dev` khi phát triển. Chạy tại thư mục gốc Backend để đường dẫn tương đối uploads/ hoạt động đúng. Server kiểm tra kết nối và truy vấn SQL trước khi lắng nghe tại 0.0.0.0, mặc định cổng 3000.

Mở CMD khác:

```cmd
curl http://localhost:3000/api/health
curl http://localhost:3000/api/health/db
```

Kiểm tra cả HTTP status và nội dung phản hồi thành công. Nếu đổi PORT, cập nhật URL tương ứng.

## 5. Tài khoản demo

| Vai trò | Email | Mật khẩu |
| --- | --- | --- |
| Admin | admin@example.com | Admin@123 |
| User | user@example.com | User@123 |

Chỉ dùng cho môi trường demo, không dùng trong production. Mật khẩu được lưu dưới dạng bcrypt hash trong seed.

## 6. Danh sách API chính

Tất cả endpoint có tiền tố `/api`.

| Method | Endpoint | Chức năng |
| --- | --- | --- |
| GET | /health | Kiểm tra Backend |
| GET | /health/db | Kiểm tra MSSQL |
| POST | /auth/login | Đăng nhập |
| GET | /auth/me | Tài khoản hiện tại |
| GET | /categories | Danh sách danh mục |
| POST | /categories | Tạo danh mục |
| PUT, DELETE | /categories/:id | Sửa, xóa danh mục |
| GET | /books | Danh sách, tìm kiếm, lọc sách |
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
| GET | /auth/admin-test | Kiểm tra quyền Admin |
| GET | /auth/user-test | Kiểm tra quyền User |
| GET | /categories/:id | Chi tiết danh mục |
| GET | /books/:id | Chi tiết sách |

Tìm kiếm: `GET /api/books?keyword=khoa&categoryId=2` (dùng CategoryID thực tế); có thể lọc thêm bằng author.

### Phân quyền

| Chức năng | Admin | User |
| --- | --- | --- |
| Sách và danh mục | CRUD | Xem |
| Người dùng | CRUD | Xem và sửa tài khoản mình trong phạm vi cho phép |
| Lịch sử đọc | CRUD toàn bộ | CRUD lịch sử của mình |
| Upload EPUB | Có | Không |

Các API tải EPUB và đọc chương hiện được cung cấp công khai.

## 7. Kiểm thử API bằng Postman

Đặt base URL `http://localhost:3000/api`. Đăng nhập bằng POST `/auth/login`, Body → raw → JSON:

```json
{
  "Email": "user@example.com",
  "Password": "User@123"
}
```

Lấy JWT từ phản hồi, chọn Authorization → Bearer Token cho các request cần đăng nhập (hoặc header `Authorization: Bearer YOUR_JWT_TOKEN`). Không đưa token thật vào tài liệu.

| Kiểm thử | Kết quả mong đợi |
| --- | --- |
| GET /auth/me | Tài khoản User |
| GET /categories | 3 danh mục |
| GET /books | 3 sách mẫu |
| GET /books/recent | Sách mới tạo |
| GET /books/most-read | Sách có lịch sử đọc |
| GET /books/:id/chapters | 3 chương của sách mẫu |
| GET /books/:id/chapters/1 | Nội dung chương đầu |
| GET /books/:id/download | File EPUB tải được |
| GET /reading-history | 2 bản ghi của User trước khi thay đổi |
| GET /users với token User | HTTP 403 |
| GET /books không có token | HTTP 401 |
| GET /users với token Admin | 2 tài khoản mẫu |

Thay `:id` bằng BookID thực tế. Lặp lại đăng nhập với Admin để kiểm tra quyền quản trị.

### Đồng bộ lịch sử đọc

Android sử dụng GET `/reading-history` để tìm bản ghi, POST `/reading-history` để tạo mới hoặc PUT `/reading-history/:id` để cập nhật theo HistoryID.

Ví dụ tạo lịch sử cho sách thứ ba chưa có lịch sử (thay BookID nếu khác):

```json
{
  "BookID": 3,
  "LastReadPosition": 2,
  "ProgressPercent": 20.0
}
```

UserID được xác định từ JWT đối với User. BookID phải tồn tại; vị trí đọc là số nguyên không âm, tiến độ từ 0 đến 100. POST mong đợi HTTP 201; nếu đã tồn tại bản ghi, dùng PUT với HistoryID thay vì BookID, body gồm LastReadPosition và ProgressPercent, mong đợi HTTP 200. GET lại lịch sử để xác nhận thay đổi.

### Upload EPUB

POST `/books/:id/epub` với token Admin, body multipart/form-data, trường file tên `epub`. Sách phải tồn tại. Backend cập nhật metadata trong database. Chỉ thử upload trên sách demo; giới hạn reverse proxy có thể thấp hơn Backend.

## 8. Kết nối Android và Web Admin

| Môi trường | Base URL |
| --- | --- |
| Máy chạy Backend | http://localhost:3000/api/ |
| Android Emulator chuẩn | http://10.0.2.2:3000/api/ |
| Thiết bị thật hoặc giả lập khác | http://IP_MAY_CHAY_BACKEND:3000/api/ |
| VPS có reverse proxy | http://IP_HOAC_DOMAIN_VPS/api/ |

Android cấu hình Base URL trong ApiClient.java; nếu có URL ảnh bìa riêng, cập nhật cùng server. Web Admin cấu hình VITE_API_BASE_URL hoặc dùng `/api` khi triển khai cùng reverse proxy. Thiết bị cần truy cập được Backend qua mạng; kiểm tra firewall và health API. HTTP chỉ dùng cho demo; triển khai thực tế nên dùng HTTPS.

## 9. Triển khai VPS (tham khảo)

Nhóm sử dụng Ubuntu, SQL Server trong Docker, PM2 và Nginx. Với môi trường demo mới, sau khi chuẩn bị database, dependencies, EPUB và `.env`:

```bash
npm install -g pm2
pm2 start npm --name reading-backend -- start
pm2 status
pm2 save
```

Trên Linux, tạo uploads bằng `mkdir -p uploads` và sao chép mẫu bằng `cp -i sample-data/*.epub uploads/`. Giữ nguyên tiến trình và cấu hình của VPS đang hoạt động; không chạy lại seed trên VPS hiện tại. Nginx có thể chuyển tiếp `/api/` đến http://localhost:3000 và phục vụ Web Admin. Khi triển khai thực tế cần HTTPS, giới hạn upload phù hợp và bảo vệ cổng database.

## 10. Xử lý lỗi thường gặp

| Lỗi | Cách kiểm tra |
| --- | --- |
| Cannot find module | Kiểm tra npm ci và dependencies |
| MSSQL connection failed | Kiểm tra dịch vụ, TCP/IP, port, login, .env; DB_INSTANCE không thay thế DB_PORT |
| Invalid object name | Kiểm tra DB_NAME và script tạo bảng |
| Seed requires an empty database | Dừng; không xóa dữ liệu hiện có để chạy seed |
| Tiếng Việt lỗi trong CMD | chcp 65001; kiểm tra encoding file SQL trong SSMS hoặc dùng sqlcmd -f 65001 |
| EADDRINUSE | Kiểm tra cổng Backend đang bị chiếm; chọn PORT khác nếu cần |
| HTTP 401 | Kiểm tra JWT và Authorization |
| HTTP 403 | Kiểm tra vai trò và quyền sở hữu |
| HTTP 404 khi tải EPUB | Kiểm tra BookID, EpubStoragePath, uploads và thư mục khởi chạy |
| HTTP 409 khi tạo lịch sử | Tìm HistoryID hiện có và dùng PUT |
| HTTP 413 khi upload | Kiểm tra giới hạn Backend và reverse proxy |
| Android không kết nối | Kiểm tra Base URL, mạng, firewall và health API |

## 11. Quản lý source code và phạm vi tái tạo

Commit script SQL, `.env.example`, README và EPUB tự tạo trong sample-data/. Không commit `.env` thật, node_modules/, uploads/, database backup, token, log nhạy cảm hoặc EPUB cá nhân. Kiểm tra git status trước khi commit.

Bộ dữ liệu demo tái tạo cấu trúc logic và các chức năng Backend, không sao chép dữ liệu thật, ID sách trên VPS, tài khoản thật hay toàn bộ môi trường triển khai. Tên một số constraint được chuẩn hóa. Các kết quả kiểm thử nêu trên là kết quả mong đợi; cần chạy kiểm thử cài đặt độc lập để xác nhận.

Repository: https://github.com/22520221/reading-app-backend
