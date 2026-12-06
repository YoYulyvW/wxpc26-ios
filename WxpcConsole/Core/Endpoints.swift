import Foundation

/// 由服务端 /openapi.yaml 生成：覆盖全部接口，供「API 调试台」使用。
struct Endpoint: Identifiable, Hashable {
    let id: String
    let path: String
    let method: String
    let summary: String
    let defaultBody: String

    init(path: String, method: String, summary: String, bodyJSON: String) {
        self.id = method + " " + path
        self.path = path
        self.method = method
        self.summary = summary
        if method == "GET" {
            self.defaultBody = ""
        } else {
            self.defaultBody = bodyJSON.isEmpty ? "{}" : bodyJSON
        }
    }
}

enum Endpoints {
    static let all: [Endpoint] = [
        Endpoint(path: "/healthz", method: "GET", summary: "健康检查", bodyJSON: """
{}
"""),
        Endpoint(path: "/pp/ihttp", method: "POST", summary: "旧版接口（event 分发）", bodyJSON: """
{
  "event": "",
  "wxid": "",
  "to_wxid": "",
  "group_wxid": "",
  "msg": {}
}
"""),
        Endpoint(path: "/pp/ihttp/{wxid}", method: "POST", summary: "旧版接口（带会话 wxid）", bodyJSON: """
{
  "event": "",
  "msg": {}
}
"""),
        Endpoint(path: "/api/Login/LoginGetQR", method: "POST", summary: "获取二维码", bodyJSON: """
{
  "deviceId": "",
  "remark": "",
  "deviceName": "",
  "proxy": {
    "proxyIp": "",
    "proxyUser": "",
    "proxyPassword": ""
  }
}
"""),
        Endpoint(path: "/api/Login/LoginCheckQR", method: "GET", summary: "检测二维码 / 登录状态", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Login/LoginCheckQR", method: "POST", summary: "检测二维码 / 登录状态", bodyJSON: """
{
  "uuid": ""
}
"""),
        Endpoint(path: "/api/Login/HeartBeat", method: "GET", summary: "心跳 / 收消息 / 转发状态", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Login/AutoHeartBeat", method: "POST", summary: "开启后台收消息（只控拉取，心跳始终在跑）", bodyJSON: """
{
  "uuid": "",
  "intervalSec": 0
}
"""),
        Endpoint(path: "/api/Login/CloseAutoHeartBeat", method: "POST", summary: "暂停后台收消息（心跳继续）", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Login/LogOut", method: "POST", summary: "退出登录（先给服务器发 logout，再停会话）", bodyJSON: """
{
  "wxid": "",
  "uuid": "",
  "deviceId": ""
}
"""),
        Endpoint(path: "/api/Login/List", method: "GET", summary: "会话列表", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Login/Devices", method: "GET", summary: "设备号缓存（跨浏览器/跨设备共享）", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Login/Devices", method: "POST", summary: "记录 / 更新一个设备号", bodyJSON: """
{
  "deviceId": "",
  "wxid": "",
  "wxname": "",
  "nickname": "",
  "avatarUrl": "",
  "remark": ""
}
"""),
        Endpoint(path: "/api/Login/Devices/Forget", method: "POST", summary: "删除设备缓存（deviceId 留空 = 清空）", bodyJSON: """
{
  "deviceId": ""
}
"""),
        Endpoint(path: "/api/Login/Resume/Start", method: "POST", summary: "会话续传（重启/升级后不扫码）", bodyJSON: """
{
  "deviceId": ""
}
"""),
        Endpoint(path: "/api/Login/Resume/Status", method: "GET", summary: "单个续传快照状态（不发连接）", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Login/Resume/List", method: "GET", summary: "全部续传快照 + 当前有效期（工作台用）", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Login/Resume/TTL", method: "GET", summary: "读取续传有效期", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Login/Resume/TTL", method: "POST", summary: "设置续传有效期", bodyJSON: """
{
  "ttl": ""
}
"""),
        Endpoint(path: "/api/Login/Resume/Forget", method: "POST", summary: "删除续传快照", bodyJSON: """
{
  "deviceId": ""
}
"""),
        Endpoint(path: "/api/Msg/SetForward", method: "POST", summary: "设置新消息 HTTP 转发目标（wxid 空 = 全局；url 空 = 关闭）", bodyJSON: """
{
  "wxid": "",
  "url": "",
  "token": "",
  "enabled": false,
  "timeoutSec": 0
}
"""),
        Endpoint(path: "/api/Msg/GetForward", method: "GET", summary: "读取新消息 HTTP 转发目标与计数（wxid 空 = 全局 + 各会话计数）", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Msg/GetForward", method: "POST", summary: "读取新消息 HTTP 转发目标与计数", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Msg/GetTelegram", method: "GET", summary: "读取 Telegram 掉线通知配置", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Msg/SetTelegram", method: "POST", summary: "保存 Telegram 掉线通知配置（落盘 data/telegram.json，0600）", bodyJSON: """
{
  "botToken": "",
  "userId": "",
  "chatId": "",
  "proxy": "",
  "clear": false
}
"""),
        Endpoint(path: "/api/Msg/TestTelegram", method: "POST", summary: "发送一条 Telegram 测试消息", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/OfficialAccounts/GetA8Key", method: "POST", summary: "取 URL 的 a8key（返回完整 URL、访问票据、标题等）", bodyJSON: """
{
  "wxid": "",
  "url": "",
  "scene": 0,
  "opCode": 0,
  "codeType": 0,
  "codeVersion": 0
}
"""),
        Endpoint(path: "/api/OfficialAccounts/GetMpA8Key", method: "POST", summary: "取公众号文章 a8key / HTML", bodyJSON: """
{
  "wxid": "",
  "url": "",
  "scene": 0,
  "opCode": 0,
  "codeType": 0,
  "codeVersion": 0
}
"""),
        Endpoint(path: "/api/OfficialAccounts/OauthAuthorize", method: "POST", summary: "公众号网页授权（返回授权范围、应用信息、跳转地址）", bodyJSON: """
{
  "wxid": "",
  "url": "",
  "appid": "",
  "scene": 0
}
"""),
        Endpoint(path: "/api/Msg/SendXml", method: "POST", summary: "通用发送 XML（链接 / 文件 / 小程序 / 名片等卡片）", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "type": 0,
  "xml": ""
}
"""),
        Endpoint(path: "/api/Msg/SendVoice", method: "POST", summary: "发送语音（AMR / SPEEX / MP3 / WAVE / SILK）", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "base64": "",
  "path": "",
  "voiceTime": 0,
  "type": 0,
  "chunk": 0
}
"""),
        Endpoint(path: "/api/Msg/SendImg", method: "POST", summary: "发送图片（base64 或服务器本地路径）", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "base64": "",
  "path": ""
}
"""),
        Endpoint(path: "/api/Msg/DownloadMsg", method: "POST", summary: "按消息 ID（或消息 XML）下载媒体（自动解析 fileid/aeskey）", bodyJSON: """
{
  "wxid": "",
  "id": "",
  "content": "",
  "thumb": false,
  "savePath": ""
}
"""),
        Endpoint(path: "/api/Msg/DownloadCdn", method: "POST", summary: "下载 CDN 对象（图片/视频/视频封面/文件）", bodyJSON: """
{
  "wxid": "",
  "fileid": "",
  "aeskey": "",
  "use": "",
  "savePath": ""
}
"""),
        Endpoint(path: "/api/Msg/SendVideo", method: "POST", summary: "发送视频（先传 CDN 再发消息）", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "path": "",
  "base64": "",
  "thumb": ""
}
"""),
        Endpoint(path: "/api/Msg/SendFile", method: "POST", summary: "发送文件", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "path": "",
  "name": "",
  "title": ""
}
"""),
        Endpoint(path: "/api/Msg/DownloadImg", method: "POST", summary: "下载 CDN 图片（fileid + aeskey 来自图片消息）", bodyJSON: """
{
  "wxid": "",
  "fileid": "",
  "aeskey": "",
  "savePath": ""
}
"""),
        Endpoint(path: "/api/Msg/StatusNotify", method: "POST", summary: "上报会话状态（进入会话 / 已读）", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "code": 0
}
"""),
        Endpoint(path: "/api/Msg/SendTxt", method: "POST", summary: "发送一条文本（不自动重试）", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "content": "",
  "type": 0,
  "at": ""
}
"""),
        Endpoint(path: "/api/Group/CreateChatRoom", method: "POST", summary: "建群", bodyJSON: """
{
  "wxid": "",
  "toWxids": "",
  "topic": ""
}
"""),
        Endpoint(path: "/api/Group/AddMember", method: "POST", summary: "拉人进群", bodyJSON: """
{
  "wxid": "",
  "chatRoomName": "",
  "toWxids": ""
}
"""),
        Endpoint(path: "/api/Group/DelMember", method: "POST", summary: "踢人出群", bodyJSON: """
{
  "wxid": "",
  "chatRoomName": "",
  "toWxids": ""
}
"""),
        Endpoint(path: "/api/Group/GetMemberDetail", method: "POST", summary: "查群成员详情", bodyJSON: """
{
  "wxid": "",
  "qid": ""
}
"""),
        Endpoint(path: "/api/Group/GetInfoDetail", method: "POST", summary: "群公告 / 群状态", bodyJSON: """
{
  "wxid": "",
  "qid": ""
}
"""),
        Endpoint(path: "/api/Group/SetName", method: "POST", summary: "改群名", bodyJSON: """
{
  "wxid": "",
  "qid": "",
  "content": ""
}
"""),
        Endpoint(path: "/api/Group/SetRemarks", method: "POST", summary: "改群备注", bodyJSON: """
{
  "wxid": "",
  "qid": "",
  "content": "",
  "bitMask": 0
}
"""),
        Endpoint(path: "/api/Group/MoveContractList", method: "POST", summary: "群在通讯录里的归属（收进 / 移出）", bodyJSON: """
{
  "wxid": "",
  "qid": "",
  "val": 0,
  "bitMask": 0
}
"""),
        Endpoint(path: "/api/Group/Quit", method: "POST", summary: "退群", bodyJSON: """
{
  "wxid": "",
  "qid": ""
}
"""),
        Endpoint(path: "/api/Group/SetAnnouncement", method: "POST", summary: "改群公告", bodyJSON: """
{
  "wxid": "",
  "qid": "",
  "content": ""
}
"""),
        Endpoint(path: "/api/Group/InviteMember", method: "POST", summary: "邀请进群（发邀请通知）", bodyJSON: """
{
  "wxid": "",
  "chatRoomName": "",
  "toWxids": ""
}
"""),
        Endpoint(path: "/api/Group/OperateAdmin", method: "POST", summary: "管理员 / 群主操作（增删管理员、转让群主）", bodyJSON: """
{
  "wxid": "",
  "qid": "",
  "toWxids": "",
  "val": 0
}
"""),
        Endpoint(path: "/api/Group/GetQRCode", method: "POST", summary: "取群二维码", bodyJSON: """
{
  "wxid": "",
  "qid": "",
  "style": 0,
  "opCode": 0
}
"""),
        Endpoint(path: "/api/Group/FacingCreate", method: "POST", summary: "面对面建群", bodyJSON: """
{
  "wxid": "",
  "password": "",
  "latitude": 0,
  "longitude": 0,
  "opCode": 0
}
"""),
        Endpoint(path: "/api/Group/ScanIntoGroup", method: "POST", summary: "扫群二维码进群", bodyJSON: """
{
  "wxid": "",
  "url": ""
}
"""),
        Endpoint(path: "/api/Group/ConsentToJoin", method: "POST", summary: "同意进群邀请", bodyJSON: """
{
  "wxid": "",
  "url": ""
}
"""),
        Endpoint(path: "/api/Friend/PassVerify", method: "POST", summary: "同意好友申请", bodyJSON: """
{
  "wxid": "",
  "v1": "",
  "v2": "",
  "scene": 0
}
"""),
        Endpoint(path: "/api/Friend/GetContact", method: "POST", summary: "通用联系人查询（批量取资料 / 验证票据）", bodyJSON: """
{
  "wxid": "",
  "userNames": [],
  "antispamTickets": [],
  "roomWxids": [],
  "getContactScene": 0,
  "chatRoomAccessVerifyTicket": "",
  "raw": false
}
"""),
        Endpoint(path: "/api/Friend/GetContractDetail", method: "POST", summary: "取联系人资料", bodyJSON: """
{
  "wxid": "",
  "towxids": "",
  "chatRoom": ""
}
"""),
        Endpoint(path: "/api/Friend/SetRemarks", method: "POST", summary: "改好友备注", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "remarks": "",
  "bitMask": 0
}
"""),
        Endpoint(path: "/api/Friend/Delete", method: "POST", summary: "删除好友", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "bitMask": 0
}
"""),
        Endpoint(path: "/api/Friend/Blacklist", method: "POST", summary: "拉黑 / 移出黑名单", bodyJSON: """
{
  "wxid": "",
  "toWxid": "",
  "val": 0,
  "bitMask": 0
}
"""),
        Endpoint(path: "/api/Friend/GetMFriend", method: "POST", summary: "手机通讯录好友", bodyJSON: """
{
  "wxid": ""
}
"""),
        Endpoint(path: "/api/Friend/FriendRelation", method: "POST", summary: "好友关系检测", bodyJSON: """
{
  "wxid": "",
  "userName": ""
}
"""),
        Endpoint(path: "/api/Pay/MchTransfer", method: "POST", summary: "获取小程序收款信息", bodyJSON: """
{
  "wxid": "",
  "mchId": "",
  "appid": "",
  "packageSign": "",
  "reqScene": 0,
  "sdkVersion": ""
}
"""),
        Endpoint(path: "/api/Pay/MchTransferConfirm", method: "POST", summary: "小程序收款确认收款", bodyJSON: """
{
  "wxid": "",
  "mchId": "",
  "appid": "",
  "transferId": "",
  "transferType": 0,
  "reqScene": 0,
  "sdkVersion": ""
}
"""),
        Endpoint(path: "/api/Wxapp/JSLogin", method: "POST", summary: "小程序 js-login（拿 code）", bodyJSON: """
{
  "wxid": "",
  "appid": ""
}
"""),
        Endpoint(path: "/api/Wxapp/JSGetSessionid", method: "POST", summary: "取小程序运行时 sessionid", bodyJSON: """
{
  "wxid": "",
  "appid": ""
}
"""),
        Endpoint(path: "/api/Wxapp/JSGetSessionidQRcode", method: "POST", summary: "取小程序码 uuid（HTTP）", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "sessionid": "",
  "timeStamp": "",
  "nonceStr": "",
  "package": "",
  "paySign": ""
}
"""),
        Endpoint(path: "/api/Wxapp/JSOperateWx", method: "POST", summary: "小程序 JS 数据操作", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "data": "",
  "opt": 0
}
"""),
        Endpoint(path: "/api/Wxapp/CloudCallFunction", method: "POST", summary: "云函数调用", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "data": ""
}
"""),
        Endpoint(path: "/api/Wxapp/GetAllMobile", method: "POST", summary: "取小程序绑定手机号", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "data": ""
}
"""),
        Endpoint(path: "/api/Wxapp/Verifyplugin", method: "POST", summary: "小程序插件校验", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "data": "",
  "opt": 0
}
"""),
        Endpoint(path: "/api/Wxapp/AddAvatar", method: "POST", summary: "OAuth 设置头像昵称", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "nickName": "",
  "aFilekey": ""
}
"""),
        Endpoint(path: "/api/Wxapp/UploadAvatarImg", method: "POST", summary: "OAuth 上传头像图片", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "jpgLink": ""
}
"""),
        Endpoint(path: "/api/Wxapp/GetRandomAvatar", method: "POST", summary: "随机头像", bodyJSON: """
{
  "wxid": "",
  "appid": ""
}
"""),
        Endpoint(path: "/api/Wxapp/AddMobile", method: "POST", summary: "绑定小程序手机号", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "mobile": ""
}
"""),
        Endpoint(path: "/api/Wxapp/DelMobile", method: "POST", summary: "解绑小程序手机号", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "mobile": ""
}
"""),
        Endpoint(path: "/api/Wxapp/CheckVerifyCode", method: "POST", summary: "校验手机验证码", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "mobile": "",
  "verifyCode": ""
}
"""),
        Endpoint(path: "/api/Wxapp/CheckVerifyCodeN", method: "POST", summary: "校验手机验证码（备用通道）", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "mobile": "",
  "verifyCode": "",
  "opcode": 0
}
"""),
        Endpoint(path: "/api/Wxapp/PostVerifyCode", method: "POST", summary: "发送手机验证码", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "mobile": "",
  "opcode": 0
}
"""),
        Endpoint(path: "/api/Wxapp/GetWxAppRecord", method: "POST", summary: "读取小程序使用记录", bodyJSON: """
{
  "wxid": ""
}
"""),
        Endpoint(path: "/api/Wxapp/AddWxAppRecord", method: "POST", summary: "上报小程序使用记录", bodyJSON: """
{
  "wxid": "",
  "username": ""
}
"""),
        Endpoint(path: "/api/Wxapp/GetUserOpenId", method: "POST", summary: "取小程序 openid / 好友关系", bodyJSON: """
{
  "wxid": "",
  "appid": "",
  "toWxId": ""
}
"""),
        Endpoint(path: "/api/Wxapp/QrcodeAuthLogin", method: "POST", summary: "扫码授权登录", bodyJSON: """
{
  "wxid": "",
  "url": ""
}
"""),
        Endpoint(path: "/api/Wxapp/QrConnectAuthorize", method: "POST", summary: "查询扫码授权信息", bodyJSON: """
{
  "wxid": "",
  "url": ""
}
"""),
        Endpoint(path: "/api/Wxapp/QrConnectConfirm", method: "POST", summary: "确认扫码授权", bodyJSON: """
{
  "wxid": "",
  "url": ""
}
"""),
        Endpoint(path: "/api/Friend/GetContractList", method: "GET", summary: "获取通讯录（type=0 读内存缓存 / type=1 全量刷新）", bodyJSON: """
{}
"""),
        Endpoint(path: "/api/Friend/GetContractList", method: "POST", summary: "获取通讯录（type=0 读缓存 / type=1 全量刷新）", bodyJSON: """
{
  "wxid": "",
  "type": 0
}
"""),
    ]
}
