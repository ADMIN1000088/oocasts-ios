import UIKit
import ReplayKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = HomeController()
        window?.makeKeyAndVisible()
        return true
    }
}

/// 浅色极简首页：说明 + 一个“开始投屏”按钮（拉起系统录屏广播选择器）
class HomeController: UIViewController {

    private let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 68, height: 68))
    private let extId = "com.oo.casts.send.broadcast"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.973, green: 0.976, blue: 0.988, alpha: 1)
        buildUI()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .darkContent }

    private func buildUI() {
        let title = UILabel()
        title.text = "小O投屏"
        title.font = .systemFont(ofSize: 30, weight: .bold)
        title.textColor = UIColor(red: 0.11, green: 0.12, blue: 0.16, alpha: 1)
        title.textAlignment = .center
        title.translatesAutoresizingMaskIntoConstraints = false

        let sub = UILabel()
        sub.text = "把 iPhone 画面投到电脑"
        sub.font = .systemFont(ofSize: 15)
        sub.textColor = UIColor(red: 0.45, green: 0.47, blue: 0.53, alpha: 1)
        sub.textAlignment = .center
        sub.translatesAutoresizingMaskIntoConstraints = false

        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 20
        card.translatesAutoresizingMaskIntoConstraints = false

        let steps = [
            ("1", "确认电脑已打开「小O投屏」"),
            ("2", "点下面的按钮，选“小O投屏录屏”"),
            ("3", "画面会立刻出现在电脑窗口里")
        ]
        var last: UIView? = nil
        for (num, text) in steps {
            let row = UIView()
            row.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(row)

            let badge = UILabel()
            badge.text = num
            badge.font = .systemFont(ofSize: 13, weight: .semibold)
            badge.textColor = .white
            badge.backgroundColor = UIColor(red: 0.11, green: 0.44, blue: 0.98, alpha: 1)
            badge.textAlignment = .center
            badge.layer.cornerRadius = 11
            badge.clipsToBounds = true
            badge.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(badge)

            let label = UILabel()
            label.text = text
            label.font = .systemFont(ofSize: 15)
            label.textColor = UIColor(red: 0.20, green: 0.22, blue: 0.27, alpha: 1)
            label.numberOfLines = 0
            label.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(label)

            row.addConstraints([
                badge.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                badge.topAnchor.constraint(equalTo: row.topAnchor, constant: 1),
                badge.widthAnchor.constraint(equalToConstant: 22),
                badge.heightAnchor.constraint(equalToConstant: 22),
                label.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 12),
                label.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                label.topAnchor.constraint(equalTo: row.topAnchor),
                label.bottomAnchor.constraint(equalTo: row.bottomAnchor)
            ])

            card.addConstraints([
                row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
                row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
            ])
            if let prev = last {
                row.topAnchor.constraint(equalTo: prev.bottomAnchor, constant: 18).isActive = true
            } else {
                row.topAnchor.constraint(equalTo: card.topAnchor, constant: 22).isActive = true
            }
            last = row
        }
        if let last = last {
            card.bottomAnchor.constraint(equalTo: last.bottomAnchor, constant: 22).isActive = true
        }

        let btn = UIButton(type: .system)
        btn.setTitle("开始投屏", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        btn.setTitleColor(.white, for: .normal)
        btn.backgroundColor = UIColor(red: 0.11, green: 0.44, blue: 0.98, alpha: 1)
        btn.layer.cornerRadius = 14
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.addTarget(self, action: #selector(startTap), for: .touchUpInside)

        picker.preferredExtension = extId
        picker.showsMicrophoneButton = false
        picker.alpha = 0.01
        picker.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(title)
        view.addSubview(sub)
        view.addSubview(card)
        view.addSubview(btn)
        view.addSubview(picker)

        view.addConstraints([
            title.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 54),
            title.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            sub.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 8),
            sub.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.topAnchor.constraint(equalTo: sub.bottomAnchor, constant: 32),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            btn.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            btn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            btn.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -36),
            btn.heightAnchor.constraint(equalToConstant: 52),
            picker.centerXAnchor.constraint(equalTo: btn.centerXAnchor),
            picker.centerYAnchor.constraint(equalTo: btn.centerYAnchor)
        ])
    }

    @objc private func startTap() {
        for v in picker.subviews {
            if let b = v as? UIButton {
                b.sendActions(for: .allTouchEvents)
                return
            }
        }
    }
}