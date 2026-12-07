
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onDocumentDeleted } = require("firebase-functions/v2/firestore");
const { setGlobalOptions } = require("firebase-functions");
const { initializeApp } = require("firebase-admin/app");
const {
    getFirestore,
    FieldValue,
    Timestamp,
} = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");
const { getStorage } = require("firebase-admin/storage");

initializeApp();

const db = getFirestore();
const messaging = getMessaging();

setGlobalOptions({
    maxInstances: 1,
    region: "asia-northeast3",
});

// 한국 날짜를 YYYY-MM-DD 형식으로 반환
function getKoreaDate(date) {
    return new Intl.DateTimeFormat("en-CA", {
        timeZone: "Asia/Seoul",
        year: "numeric",
        month: "2-digit",
        day: "2-digit",
    }).format(date);
}

// 기준 날짜에서 며칠 뒤 또는 전 날짜 계산
function getDateOffset(dateKey, offset) {
    const [year, month, day] = dateKey.split("-").map(Number);
    const date = new Date(Date.UTC(year, month - 1, day + offset));
    return date.toISOString().slice(0, 10);
}

// 한국 날짜의 시작 시각과 다음 날 시작 시각을 UTC로 변환
function getKoreaDateRange(dateKey) {
    const [year, month, day] = dateKey.split("-").map(Number);

    const start = new Date(
        Date.UTC(year, month - 1, day) - 9 * 60 * 60 * 1000,
    );

    const end = new Date(start.getTime() + 24 * 60 * 60 * 1000);

    return {
        start: Timestamp.fromDate(start),
        end: Timestamp.fromDate(end),
    };
}

// 알림 제목과 내용
function makeNotification(task, type) {
    if (type === "d3") {
        return {
            title: "업무 마감 3일 전!",
            body: `${task.title || "업무"} 마감이 3일 남았어요.`,
        };
    }

    if (type === "d1") {
        return {
            title: "업무 마감 하루 전!",
            body: `${task.title || "업무"} 마감이 내일이에요.`,
        };
    }

    // 지연 알림 (마감 1~3일 지남)
    if (type === "overdue1" || type === "overdue2" || type === "overdue3") {
        const days = Number(type.slice(-1));
        return {
            title: `업무 마감이 ${days}일 지났어요`,
            body: `${task.title || "업무"}를 아직 완료하지 않았어요. 완료했다면 앱에서 완료 처리해 주세요.`,
        };
    }

    return {
        title: "오늘 업무 마감일이에요!",
        body: `${task.title || "업무"}를 오늘까지 완료해 주세요.`,
    };
}

// 알림 종류(d3·d1·dDay·overdue1~3) → 업무의 알림 설정(reminders) 이름
// 지연(overdue1~3)은 앱에서 고를 수 없고 항상 보낸다.
function reminderKey(type) {
    return type.startsWith("overdue") ? "overdue" : type;
}

// 특정 한국 날짜에 마감하는 업무만 조회
async function getTasksForDate(dateKey) {
    const range = getKoreaDateRange(dateKey);

    return db.collectionGroup("tasks")
        .where("dueAt", ">=", range.start)
        .where("dueAt", "<", range.end)
        .get();
}

// 매일 오전 9시, 한국 시간 기준 실행
exports.sendDeadlineReminders = onSchedule(
    {
        schedule: "0 9 * * *",
        timeZone: "Asia/Seoul",
        maxInstances: 1,
    },
    async () => {
        const today = getKoreaDate(new Date());

        console.log(`마감 알림 확인 시작: ${today}`);

        // D-3, D-1, 당일, 지연(D+1~D+3)에 해당하는 날짜
        const targets = [
            {
                date: getDateOffset(today, 3),
                type: "d3",
            },
            {
                date: getDateOffset(today, 1),
                type: "d1",
            },
            {
                date: today,
                type: "dDay",
            },
            // 지연: 마감이 1·2·3일 지났는데 아직 안 끝낸 업무 (D+3까지만 보낸다)
            {
                date: getDateOffset(today, -1),
                type: "overdue1",
            },
            {
                date: getDateOffset(today, -2),
                type: "overdue2",
            },
            {
                date: getDateOffset(today, -3),
                type: "overdue3",
            },
        ];

        // 필요한 날짜의 업무만 조회
        const results = await Promise.all(
            targets.map((target) => getTasksForDate(target.date)),
        );

        const userCache = new Map();
        let sentCount = 0;

        for (let i = 0; i < targets.length; i++) {
            const target = targets[i];
            const tasksSnapshot = results[i];

            console.log(
                `${target.type} 조회: ${tasksSnapshot.size}개 업무`,
            );

            for (const taskDoc of tasksSnapshot.docs) {
                const task = taskDoc.data();

                console.log(
                    `업무 확인: ${task.title || taskDoc.id}`,
                );

                // 팀 경로 확인
                const teamRef = taskDoc.ref.parent.parent;

                if (!teamRef) {
                    console.log("발송 제외: 팀 경로를 확인할 수 없음");
                    continue;
                }

                // 완료된 업무 제외
                if (task.status === "done") {
                    console.log("발송 제외: 이미 완료된 업무");
                    continue;
                }

                // 담당자 확인
                const uid = task.assigneeId;

                if (!uid) {
                    console.log("발송 제외: 담당자 ID가 없음");
                    continue;
                }

                // 알림 시점 설정 확인
                const reminders = Array.isArray(task.reminders)
                    ? task.reminders
                    : [];

                // 지연 알림(overdue1~3)은 설정과 상관없이 항상 보낸다 (앱에서 고를 수 없음)
                const isOverdue = target.type.startsWith("overdue");

                if (!isOverdue && !reminders.includes(reminderKey(target.type))) {
                    console.log(
                        `발송 제외: ${target.type} 알림이 설정되어 있지 않음`,
                    );
                    continue;
                }

                // 담당자 정보 조회
                if (!userCache.has(uid)) {
                    const userSnapshot = await db
                        .collection("users")
                        .doc(uid)
                        .get();

                    userCache.set(uid, userSnapshot);
                }

                const userSnapshot = userCache.get(uid);

                if (!userSnapshot.exists) {
                    console.log("발송 제외: 담당자 사용자 문서가 없음");
                    continue;
                }

                const user = userSnapshot.data();

                // 마감 알림 설정 확인 (25 "마감 리마인드"는 D-3·D-1·당일에만 적용)
                // 지연 알림(overdue1~3)은 이 설정을 꺼도 항상 보낸다
                if (!isOverdue && user.remindDeadline === false) {
                    console.log("발송 제외: 사용자가 마감 알림을 꺼둠");
                    continue;
                }

                // 앱 안 알림 목록(26)에 저장 — 토큰이 없어도 저장해서 앱 종 아이콘에 보이게 한다
                // 문서 ID를 정해 두어서 같은 날 다시 실행해도 한 번만 생긴다
                const inboxRef = db
                    .collection("users")
                    .doc(uid)
                    .collection("notifications")
                    .doc(`${teamRef.id}_${taskDoc.id}_${target.type}_${today}`);

                const inboxSnapshot = await inboxRef.get();

                if (!inboxSnapshot.exists) {
                    const inbox = makeNotification(task, target.type);

                    await inboxRef.set({
                        // 26 알림 화면 아이콘: 마감 알림 / 지연 알림
                        type: target.type.startsWith("overdue") ? "overdue" : "deadline",
                        title: inbox.title,
                        body: inbox.body,
                        // 26에서 누르면 그 업무 상세(11)로 간다
                        link: `/tasks/${taskDoc.id}`,
                        read: false,
                        teamId: teamRef.id,
                        taskId: taskDoc.id,
                        createdAt: FieldValue.serverTimestamp(),
                    });

                    console.log(`앱 알림 저장: ${task.title} / ${uid}`);
                }

                // FCM 토큰 확인
                const token = user.fcmToken;

                if (!token) {
                    console.log(`발송 제외: FCM 토큰이 없음 (담당자 ${uid})`);
                    continue;
                }

                console.log(
                    `발송 조건 확인 완료: ${task.title} / ${uid} / ${target.type}`,
                );

                // 같은 업무의 같은 날짜 알림 중복 방지
                const logId = `${target.type}_${today}`;

                const logRef = taskDoc.ref
                    .collection("notificationLogs")
                    .doc(logId);

                const alreadyClaimed = await db.runTransaction(
                    async (transaction) => {
                        const logSnapshot = await transaction.get(logRef);

                        if (logSnapshot.exists) {
                            return true;
                        }

                        transaction.set(logRef, {
                            type: target.type,
                            date: today,
                            status: "sending",
                            createdAt: FieldValue.serverTimestamp(),
                        });

                        return false;
                    },
                );

                if (alreadyClaimed) {
                    console.log(
                        `발송 제외: 이미 발송 기록이 존재함 (${logId})`,
                    );
                    continue;
                }

                try {
                    const notification = makeNotification(
                        task,
                        target.type,
                    );

                    const messageId = await messaging.send({
                        token,
                        notification,
                        data: {
                            teamId: teamRef.id,
                            taskId: taskDoc.id,
                            type: target.type,
                        },
                        android: {
                            priority: "high",
                        },
                    });

                    await logRef.update({
                        status: "sent",
                        sentAt: FieldValue.serverTimestamp(),
                    });

                    sentCount++;

                    console.log(
                        `알림 발송 성공: ${task.title}`,
                    );
                    console.log(`FCM 메시지 ID: ${messageId}`);
                } catch (error) {
                    console.error("FCM 발송 실패!");
                    console.error("업무:", task.title);
                    console.error("담당자 UID:", uid);
                    console.error("오류 코드:", error.code);
                    console.error("오류 내용:", error.message);

                    // 유효하지 않은 토큰 제거
                    if (
                        error.code === "messaging/registration-token-not-registered" ||
                        error.code === "messaging/invalid-registration-token"
                    ) {
                        await db.collection("users").doc(uid).update({
                            fcmToken: FieldValue.delete(),
                        });

                        console.log("유효하지 않은 FCM 토큰 삭제 완료");
                    }

                    // 실패한 알림 기록 삭제
                    await logRef.delete();
                }
            }
        }

        console.log(
            `마감 알림 확인 완료. 발송 수: ${sentCount}`,
        );
    },
);

// ───────────── 업무 삭제 정리 ─────────────
// 앱에서 업무(teams/{teamId}/tasks/{taskId})를 지우면 자동으로 실행된다.
// 그 업무 아래 댓글(comments)·과제물 정보(submissions)·AI 평가(evaluations)와
// Storage의 과제물 PDF(teams/{teamId}/tasks/{taskId}/…)를 모두 지운다.
// 앱에서는 "올린 사람만" 과제물을 지울 수 있어서, 다른 팀원 파일은 서버가 대신 정리한다.
// (서버는 보안 규칙의 제한을 받지 않는다. 지역은 Firestore와 같은 asia-northeast3)
exports.cleanupDeletedTask = onDocumentDeleted(
    "teams/{teamId}/tasks/{taskId}",
    async (event) => {
        const { teamId, taskId } = event.params;
        const taskRef = db.doc(`teams/${teamId}/tasks/${taskId}`);

        // 1) Firestore: 업무 아래 하위 문서(댓글·과제물 정보·평가) 전부 삭제
        await db.recursiveDelete(taskRef);

        // 2) Storage: 그 업무 폴더의 PDF 전부 삭제
        await getStorage()
            .bucket("teama-9c9cf.firebasestorage.app")
            .deleteFiles({ prefix: `teams/${teamId}/tasks/${taskId}/` });

        console.log(`업무 삭제 정리 완료: ${teamId}/${taskId}`);
    },
);

// 팀 삭제 정리 (25 팀 삭제, 팀장만)
// 앱은 팀 문서 하나만 지우고, 그 아래 데이터는 여기서 서버가 정리한다.
// (Firestore는 문서를 지워도 하위 컬렉션이 남아서)
exports.cleanupDeletedTeam = onDocumentDeleted(
    "teams/{teamId}",
    async (event) => {
        const { teamId } = event.params;
        const teamRef = db.doc(`teams/${teamId}`);

        // 1) Firestore: 팀원·업무(댓글·과제물 정보·평가)·일정·게시판(댓글) 전부 삭제
        await db.recursiveDelete(teamRef);

        // 2) Storage: 그 팀 폴더의 과제물 PDF 전부 삭제
        await getStorage()
            .bucket("teama-9c9cf.firebasestorage.app")
            .deleteFiles({ prefix: `teams/${teamId}/` });

        console.log(`팀 삭제 정리 완료: ${teamId}`);
    },
);
