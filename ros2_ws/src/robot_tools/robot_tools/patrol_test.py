import subprocess
import time
import math

from .minirobot_sdk import Robot

#角度归一化、计算机器人当前朝向与目标之间的最短角度差
def angle_error(angle):
    return math.atan2(
        math.sin(angle),
        math.cos(angle)
    )

#自主化验收
def main():
    #创建sdk对象，后续获取机器人状态
    robot = Robot()
    process = None
    try:
        # 重置仓储场景
        robot.reset_scene("warehouse")
        # 启动 C++ 巡检节点,启动外部程序，类似于在终端执行ros2 run robot_control patrol_robot
        process = subprocess.Popen([
            "ros2",
            "run",
            "robot_control",
            "patrol_robot"
        ])
        #设置单调时钟获取当前时间
        deadline = time.monotonic() + 240.0
        #循环监控C++巡检程序
        while process.poll() is None:
            if time.monotonic() > deadline:
                process.terminate()
                process.wait(timeout=5)
                robot.stop()
                print("FAIL: patrol timeout")
                return 1
            # 读取仿真状态
            state = robot.get_state()
            time.sleep(0.5)
        state = robot.get_state()
        # 后续根据 SDK 返回字段检查：
        # 1. 巡检路线
        # 2. 最终位置
        # 3. 最终航向
        # 4. 机器人速度
        # 5. 碰撞次数
        return 0 if process.returncode == 0 else 1
    except Exception as e:
        if process and process.poll() is None:
            process.terminate()
        try:
            robot.stop()
        except Exception:
            pass
        print("FAIL:", e)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())