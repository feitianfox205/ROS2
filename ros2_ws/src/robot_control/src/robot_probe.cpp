#include <rclcpp/rclcpp.hpp>
#include "../include/robot_control/robot.hpp"

class RobotProbe : public rclcpp::Node
{
public:
    RobotProbe() : Node("robot_probe")
    {
        RCLCPP_INFO_STREAM(this->get_logger(), "Robot Probe Node Start....");
    }

    bool Run()
    {
        Robot robot;
        auto pose = robot.get_pose();
        RCLCPP_INFO_STREAM(this->get_logger(), "x:" << pose.x << " y:" << pose.y << " theta:" << pose.theta);
        RCLCPP_INFO_STREAM(this->get_logger(), "front distance:" << robot.front_distance());
        return true;
    }

private:
};

int main(int argc, char **argv)
{
    rclcpp::init(argc, argv);
    auto node = std::make_shared<RobotProbe>();
    bool success = node->Run();
    rclcpp::spin(node);
    rclcpp::shutdown();
    return success ? 0 : 1;
};
