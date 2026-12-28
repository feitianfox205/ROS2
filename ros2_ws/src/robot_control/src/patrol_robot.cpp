#include <rclcpp/rclcpp.hpp>
#include "../include/robot_control/robot.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <memory>

struct Waypoint
{
    const char *name;
    double x;
    double y;
};

class PatrolRobot : public rclcpp::Node
{
public:
    PatrolRobot() : Node("patrol_robot"), route_{{{"B", 10.5, 1.5},
                                                  {"C", 10.5, 6.5},
                                                  {"D", 1.5, 6.5},
                                                  {"A", 1.5, 1.5}}}
    {
        RCLCPP_INFO_STREAM(this->get_logger(), "Patrol Robot Node Start....");
    }

    bool Run()
    {
        for(const auto &point: route_)
        {
            RCLCPP_INFO_STREAM(this->get_logger(),"Moving to waypoint:"<<point.name);
            if(!DriveToPoint(point))
            {
                robot_.stop();
                return false;
            }
        }

        if(!RotateToHeading(0.0))
        {
            robot_.stop();
            return false;
        }
        robot_.stop();
        RCLCPP_INFO(this->get_logger(),"Patrol completed successfully");
        return true;
    }

private:
    //角度归一化，将任意弧度转到[-pi,pi]中
    double NormalizeAngle(double angle)
    {
        return std::atan2(std::sin(angle),std::cos(angle));
    }

    //
    bool DriveToPoint(const Waypoint& point)
    {
        rclcpp::WallRate rate(5.0);
        auto start = std::chrono::steady_clock::now();
        // int cycle =0;
        while(rclcpp::ok())
        {
            auto elapsed = std::chrono::duration<double>(std::chrono::steady_clock::now()- start).count();
            //运行超时
            if (elapsed > 60.0)
            {
                robot_.stop();
                RCLCPP_ERROR(this->get_logger(),"Waypoint %s timeout",point.name);
                return false;
            }

            auto pose = robot_.get_pose();
            double dx = point.x - pose.x;
            double dy = point.y - pose.y;
            double distance = std::hypot(dx,dy);
            //到达判断,只作为距离的判断，对于简单的巡检暂时不做角度到达要求
            if(distance <= 0.08)
            {
                robot_.stop();
                RCLCPP_INFO_STREAM(this->get_logger(),"Reached WayPoint:"<<point.name);
                return true;
            }
            //障碍物检测判断
            if(robot_.front_distance()<0.8)
            {
                robot_.stop();
                RCLCPP_ERROR_STREAM(this->get_logger(),"Obstacle detected before "<<point.name);
                return false;
            }

            //计算目标角度
            double target_theta = std::atan2(dy,dx);
            //计算当前角度与目标角度的差
            double error = NormalizeAngle(target_theta - pose.theta);
            double v =0,w=0;
            //大于0.1弧度只执行旋转指令
            if(std::abs(error) > 0.1)
            {
                w = std::clamp(2.0 * error,-0.8,0.8);
            }
            else
            {
                //计算出角速度与线速度
                v = std::clamp(0.35 * distance,0.08,0.35);
                w = std::clamp(1.5 * error,-0.30,0.30);
            }

            robot_.set_velocity(v,w);
            rate.sleep();
        }

        robot_.stop();
        return false;
    }

    bool RotateToHeading(double target_theta)
    {
        rclcpp::WallRate rate(5.0);
        auto start = std::chrono::steady_clock::now();

        while(rclcpp::ok())
        {
            auto elapsed = std::chrono::duration<double>(std::chrono::steady_clock::now()- start).count();
            if (elapsed > 12.0)
            {
                robot_.stop();
                RCLCPP_ERROR(this->get_logger(),"Heading alignment timeout");
                return false;
            }
            auto pose = robot_.get_pose();
            double error = NormalizeAngle(target_theta - pose.theta);

            if (std::abs(error) < 0.05)
            {
                robot_.stop();
                RCLCPP_INFO(this->get_logger(),"Heading aligned");
                return true;
            }

            double w = std::clamp(2.0 * error,-0.8,0.8);
            robot_.set_velocity(0.0, w);
            rate.sleep();
        }
        robot_.stop();
        return false;

        
    }

private:
    Robot robot_;
    std::array<Waypoint, 4> route_;
};

int main(int argc, char **argv)
{
     rclcpp::init(argc, argv);
    auto node = std::make_shared<PatrolRobot>();
    bool success = node->Run();
    rclcpp::shutdown();
    return success ? 0 : 1;
}