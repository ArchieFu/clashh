# ClashH 官网

主仓库 `website/` 下的 Vue 3 + Vite 官网工程骨架，当前为占位页，待替换为正式官网内容。

## 本地开发

```bash
npm install
npm run dev
```

开发服务器默认地址为 `http://127.0.0.1:5173/`。

## 构建

```bash
npm run build
npm run preview
```

构建产物输出到 `dist/`。

## 目录

```text
website/
├── index.html
├── vite.config.js
└── src/
    ├── main.js
    ├── pages/HomePage.vue
    └── styles/site.css
```

公开图片等静态资源放在 `public/` 下，通过 `/文件名` 引用；新增多页入口时在 `vite.config.js` 的 `rollupOptions.input` 和 `src/main.js` 的 `pages` 中登记。

## 部署

Cloudflare Pages 直接连接主仓库：

- Root directory：`website`
- Build command：`npm ci && npm run build`
- Build output directory：`dist`
